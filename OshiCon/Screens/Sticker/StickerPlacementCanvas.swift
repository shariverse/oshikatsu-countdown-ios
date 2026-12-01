//
//  StickerPlacementCanvas.swift
//  OshiCon
//

import SwiftUI

/// 置く画面で、ステッカーを動かす面。画面いっぱいに置き、位置は地と同じ縦長の枠（`AppearanceBackgroundLayout.photoFrame`）に対する割合で持つ。
///
/// - ドラッグで動かす（触ったステッカーを選ぶ）。2 本指で、選んでいるステッカーの大きさと傾きを変える
/// - 選んだステッカーの右下のつまみ 1 本でも、回して大きくできる。左上の × で外す
/// - 何も無い所を押すと、選ぶのをやめる
/// - 読み上げでは、ステッカーを 1 枚ずつ要素にし、操作（前へ・後ろへ・複製・削除・大きく・小さく・回す・動かす）を出す
struct StickerPlacementCanvas: View {
    @Binding var draft: StickerPlacementDraft
    /// 置けない所（上の端から。pt）。ステッカーの中心をここより下に収める。予定の詳細の上の写真の帯。
    var blockedTopHeight: CGFloat = 0

    @Environment(\.appTheme) private var theme

    /// 操作を始めたときの、選んでいるステッカー（2 本指・つまみ）。
    @State private var gestureStart: PlacedSticker?
    /// ドラッグを始めたときのステッカー。
    @State private var dragStart: PlacedSticker?

    static let coordinateSpaceName = "stickerPlacementCanvas"

    var body: some View {
        GeometryReader { proxy in
            let frame = AppearanceBackgroundLayout(containerSize: proxy.size).photoFrame
            ZStack(alignment: .topLeading) {
                // 何も無い所を押すと、選ぶのをやめる
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        draft.select(nil)
                    }
                    .accessibilityHidden(true)
                ForEach(Array(draft.stickers.enumerated()), id: \.element.id) { index, sticker in
                    item(sticker, number: index + 1, frame: frame, containerSize: proxy.size)
                }
                if let selected = draft.selected {
                    StickerSelectionFrame(
                        sticker: selected,
                        frame: frame,
                        onDelete: { delete(selected.id) },
                        handleGesture: handleGesture(for: selected, frame: frame)
                    )
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .coordinateSpace(.named(Self.coordinateSpaceName))
            .simultaneousGesture(twoFingerGesture)
        }
    }

    // MARK: - ステッカー

    private func item(_ sticker: PlacedSticker, number: Int, frame: CGRect, containerSize: CGSize) -> some View {
        let side = sticker.side(in: frame)
        return StickerImageView(fileName: sticker.fileName, hasOutline: sticker.hasOutline, hasShadow: sticker.hasShadow, side: side)
            .contentShape(Rectangle())
            .rotationEffect(.degrees(sticker.rotation))
            .position(sticker.center(in: frame))
            .gesture(dragGesture(for: sticker, frame: frame))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("ステッカー \(number)"))
            .accessibilityAddTraits(draft.selectedID == sticker.id ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction {
                draft.select(sticker.id)
            }
            .accessibilityActions {
                accessibilityActions(for: sticker.id)
            }
            .accessibilityIdentifier("stickerPlacement.sticker")
    }

    @ViewBuilder private func accessibilityActions(for id: PlacedSticker.ID) -> some View {
        let move = StickerPlacementDraft.accessibilityMoveStep
        Button("前へ") { draft.bringForward(id) }
        Button("後ろへ") { draft.sendBackward(id) }
        Button("複製") { duplicate(id) }
        Button("削除") { delete(id) }
        Button("大きく") { draft.scale(id, by: StickerPlacementDraft.accessibilityScaleFactor) }
        Button("小さく") { draft.scale(id, by: 1 / StickerPlacementDraft.accessibilityScaleFactor) }
        Button("右に回す") { draft.rotate(id, by: StickerPlacementDraft.accessibilityRotationStep) }
        Button("左に回す") { draft.rotate(id, by: -StickerPlacementDraft.accessibilityRotationStep) }
        Button("上へ動かす") { draft.move(id, dx: 0, dy: -move) }
        Button("下へ動かす") { draft.move(id, dx: 0, dy: move) }
        Button("左へ動かす") { draft.move(id, dx: -move, dy: 0) }
        Button("右へ動かす") { draft.move(id, dx: move, dy: 0) }
    }

    private func duplicate(_ id: PlacedSticker.ID) {
        draft.duplicate(id)
    }

    private func delete(_ id: PlacedSticker.ID) {
        draft.delete(id)
    }

    // MARK: - 操作

    /// 1 本指のドラッグ: 触ったステッカーを選び、動かす。
    private func dragGesture(for sticker: PlacedSticker, frame: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.coordinateSpaceName))
            .onChanged { value in
                if dragStart == nil {
                    draft.select(sticker.id)
                    draft.beginGesture()
                    dragStart = sticker
                }
                guard let start = dragStart, frame.width > 0, frame.height > 0 else {
                    return
                }
                let minimumY = blockedCenterY(frame: frame)
                draft.applyGesture(to: start.id) { moving in
                    moving.centerX = start.centerX + value.translation.width / frame.width
                    moving.centerY = max(start.centerY + value.translation.height / frame.height, minimumY)
                }
            }
            .onEnded { _ in
                draft.endGesture()
                dragStart = nil
            }
    }

    /// 2 本指: 選んでいるステッカーの大きさと傾きを変える。
    private var twoFingerGesture: some Gesture {
        MagnifyGesture()
            .simultaneously(with: RotateGesture())
            .onChanged { value in
                guard let selected = draft.selected else {
                    return
                }
                if gestureStart == nil {
                    draft.beginGesture()
                    gestureStart = selected
                }
                guard let start = gestureStart else {
                    return
                }
                let magnification = value.first?.magnification ?? 1
                let rotation = value.second?.rotation.degrees ?? 0
                draft.applyGesture(to: start.id) { sticker in
                    sticker.size = start.size * magnification
                    sticker.rotation = start.rotation + rotation
                }
            }
            .onEnded { _ in
                if gestureStart != nil {
                    draft.endGesture()
                }
                gestureStart = nil
            }
    }

    /// 右下のつまみ: 中心からの距離で大きさを、角度で傾きを変える。
    private func handleGesture(for sticker: PlacedSticker, frame: CGRect) -> AnyGesture<DragGesture.Value> {
        let center = sticker.center(in: frame)
        return AnyGesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.coordinateSpaceName))
                .onChanged { value in
                    if gestureStart == nil {
                        draft.beginGesture()
                        gestureStart = sticker
                    }
                    guard let start = gestureStart else {
                        return
                    }
                    let startVector = CGVector(dx: value.startLocation.x - center.x, dy: value.startLocation.y - center.y)
                    let vector = CGVector(dx: value.location.x - center.x, dy: value.location.y - center.y)
                    let startLength = hypot(startVector.dx, startVector.dy)
                    guard startLength > 1 else {
                        return
                    }
                    let scale = hypot(vector.dx, vector.dy) / startLength
                    let angle = atan2(vector.dy, vector.dx) - atan2(startVector.dy, startVector.dx)
                    draft.applyGesture(to: start.id) { changing in
                        changing.size = start.size * scale
                        changing.rotation = start.rotation + Double(angle) * 180 / .pi
                    }
                }
                .onEnded { _ in
                    draft.endGesture()
                    gestureStart = nil
                }
        )
    }

    /// 置けない所より下に収める、中心の縦の位置の下限（枠の高さに対する割合）。
    private func blockedCenterY(frame: CGRect) -> Double {
        guard blockedTopHeight > 0, frame.height > 0 else {
            return 0
        }
        return Double((blockedTopHeight - frame.minY) / frame.height)
    }
}

/// 選んでいるステッカーの枠（点線）と、左上の × （外す）・右下のつまみ（回して大きくする）。ステッカーと一緒に傾ける。
private struct StickerSelectionFrame: View {
    let sticker: PlacedSticker
    let frame: CGRect
    let onDelete: () -> Void
    let handleGesture: AnyGesture<DragGesture.Value>

    @Environment(\.appTheme) private var theme

    /// つまみの大きさ（pt）。押せる範囲は 44pt にする。
    private static let handleSize: CGFloat = 30

    var body: some View {
        let side = sticker.side(in: frame) + 12
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                .foregroundStyle(theme.palette.brand.color)
                .frame(width: side, height: side)
                .allowsHitTesting(false)
            Button(action: onDelete) {
                handle(systemImage: "xmark")
            }
            .buttonStyle(.plain)
            .offset(x: -side / 2, y: -side / 2)
            .accessibilityLabel(Text("削除"))
            .accessibilityIdentifier("stickerPlacement.deleteHandle")
            handle(systemImage: "arrow.clockwise")
                .gesture(handleGesture)
                .offset(x: side / 2, y: side / 2)
                .accessibilityHidden(true)
        }
        .rotationEffect(.degrees(sticker.rotation))
        .position(sticker.center(in: frame))
    }

    private func handle(systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(theme.palette.onBrand.color)
            .frame(width: Self.handleSize, height: Self.handleSize)
            .background(theme.palette.brand.color, in: Circle())
            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            .frame(width: 44, height: 44)
            .contentShape(Circle())
    }
}

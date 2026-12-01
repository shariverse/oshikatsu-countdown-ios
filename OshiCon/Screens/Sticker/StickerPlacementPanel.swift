//
//  StickerPlacementPanel.swift
//  OshiCon
//

import SwiftUI

/// 置く画面の棚の板。棚から足す・置いた枚数（4 / 10）・選んだ 1 枚の白いふちと影・元に戻す・やり直し。
///
/// 1 つの行き先に置けるのは 10 枚まで。いっぱいになったら棚を薄くし、外し方を案内する（押すと、置く画面が上限の案内を出す）。
struct StickerPlacementPanel: View {
    @Binding var draft: StickerPlacementDraft
    let shelf: [ShelfSticker]
    /// 「作る」を押したとき。nil なら「作る」を出さない。
    let onMake: (() -> Void)?
    /// 棚のステッカーを押したとき。
    let onAdd: (ShelfSticker) -> Void

    @Environment(\.appTheme) private var theme

    /// 棚のステッカーの枠の大きさ（pt）。
    private static let itemSize: CGFloat = 52

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        if let onMake {
                            Button(action: onMake) {
                                VStack(spacing: 2) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 18, weight: .bold))
                                    Text("作る")
                                        .font(theme.typography.text(.caption2, weight: .bold))
                                }
                                .foregroundStyle(theme.palette.brand.color)
                                .frame(width: Self.itemSize, height: Self.itemSize)
                                .background(theme.palette.brandContainer.color.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                                        .foregroundStyle(theme.palette.brand.color)
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("ステッカーを作る"))
                            .accessibilityIdentifier("stickerPlacement.make")
                        }
                        ForEach(Array(shelf.enumerated()), id: \.element.id) { index, sticker in
                            Button {
                                onAdd(sticker)
                            } label: {
                                StickerImageView(
                                    fileName: sticker.fileName,
                                    hasOutline: sticker.hasOutline,
                                    hasShadow: false,
                                    side: Self.itemSize - 12
                                )
                                    .frame(width: Self.itemSize, height: Self.itemSize)
                                    .background(theme.palette.surfaceContainer.color, in: RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("ステッカー \(index + 1)"))
                            .accessibilityHint(Text("この画面に足します"))
                            .accessibilityIdentifier("stickerPlacement.shelfItem")
                        }
                    }
                }
                .opacity(draft.isFull ? 0.4 : 1)
                countLabel
            }
            if draft.isFull {
                Text("足すときは、置いたステッカーを選んで「削除」してください")
                    .font(theme.typography.text(.caption))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 14) {
                toggle("白いふち", isOn: draft.selected?.hasOutline ?? false, identifier: "stickerPlacement.outline") { sticker, isOn in
                    sticker.hasOutline = isOn
                }
                toggle("影", isOn: draft.selected?.hasShadow ?? false, identifier: "stickerPlacement.shadow") { sticker, isOn in
                    sticker.hasShadow = isOn
                }
                Spacer(minLength: 0)
                roundButton(systemImage: "arrow.uturn.backward", label: "取り消す", identifier: "stickerPlacement.undo") {
                    draft.undo()
                }
                .disabled(!draft.canUndo)
                roundButton(systemImage: "arrow.uturn.forward", label: "やり直す", identifier: "stickerPlacement.redo") {
                    draft.redo()
                }
                .disabled(!draft.canRedo)
            }
        }
        .padding(12)
        .frame(maxWidth: 560)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(theme.palette.outlineVariant.color, lineWidth: 0.5))
    }

    private var countLabel: some View {
        let count = draft.stickers.count
        let limit = StickerPlacementRules.maxStickersPerTarget
        return Text(verbatim: "\(count) / \(limit)")
            .font(theme.typography.numeral(size: 14, weight: draft.isFull ? .heavy : .bold, relativeTo: .footnote))
            .foregroundStyle(draft.isFull ? theme.palette.brand.color : theme.palette.onSurfaceVariant.color)
            .fixedSize()
            .accessibilityLabel(Text("置いたステッカー \(count) 枚（\(limit) 枚まで）"))
            .accessibilityIdentifier("stickerPlacement.count")
    }

    /// 選んだ 1 枚に効く切り替え。何も選んでいなければ押せない。
    private func toggle(
        _ title: LocalizedStringKey,
        isOn: Bool,
        identifier: String,
        change: @escaping (inout PlacedSticker, Bool) -> Void
    ) -> some View {
        Toggle(isOn: Binding {
            isOn
        } set: { newValue in
            guard let id = draft.selectedID else {
                return
            }
            draft.update(id) { change(&$0, newValue) }
        }) {
            Text(title)
                .font(theme.typography.text(.footnote, weight: .bold))
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        .fixedSize()
        .disabled(draft.selected == nil)
        .accessibilityIdentifier(identifier)
    }

    private func roundButton(
        systemImage: String,
        label: LocalizedStringKey,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 38, height: 38)
                .background(theme.palette.surface.color, in: Circle())
                .overlay(Circle().strokeBorder(theme.palette.outlineVariant.color, lineWidth: 0.5))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(theme.palette.onSurface.color)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(identifier)
    }
}

/// 選んだステッカーの上に出す操作（前へ・後ろへ・複製・削除）。画面の外にはみ出さないよう収める。
struct StickerPlacementActionBar: View {
    let sticker: PlacedSticker
    @Binding var draft: StickerPlacementDraft
    /// ステッカーを置く枠（`AppearanceBackgroundLayout.photoFrame`）。
    let frame: CGRect
    let containerSize: CGSize
    let safeAreaInsets: EdgeInsets

    @Environment(\.appTheme) private var theme
    @State private var barSize = CGSize(width: 260, height: 48)

    var body: some View {
        HStack(spacing: 2) {
            action("前へ", systemImage: "square.3.layers.3d.top.filled", identifier: "stickerPlacement.forward") {
                draft.bringForward(sticker.id)
            }
            .disabled(!draft.canMove(sticker.id, forward: true))
            action("後ろへ", systemImage: "square.3.layers.3d.bottom.filled", identifier: "stickerPlacement.backward") {
                draft.sendBackward(sticker.id)
            }
            .disabled(!draft.canMove(sticker.id, forward: false))
            action("複製", systemImage: "plus.square.on.square", identifier: "stickerPlacement.duplicate") {
                draft.duplicate(sticker.id)
            }
            .disabled(draft.isFull)
            action("削除", systemImage: "trash", identifier: "stickerPlacement.delete", isDestructive: true) {
                draft.delete(sticker.id)
            }
        }
        .padding(4)
        .background(theme.palette.surface.color, in: Capsule())
        .overlay(Capsule().strokeBorder(theme.palette.outlineVariant.color, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
        .fixedSize()
        .onGeometryChange(for: CGSize.self) { $0.size } action: { barSize = $0 }
        .position(position)
    }

    /// ステッカーの上（入らなければ下）に置き、画面の左右・上下の端からはみ出さないようにする。
    private var position: CGPoint {
        let center = sticker.center(in: frame)
        let half = sticker.side(in: frame) / 2 + 16 + barSize.height / 2
        let top = safeAreaInsets.top + 120
        let bottom = containerSize.height - safeAreaInsets.bottom - 160
        var y = center.y - half
        if y < top {
            y = center.y + half
        }
        y = min(max(y, top), max(bottom, top))
        let margin = barSize.width / 2 + 8
        let x = min(max(center.x, margin), max(containerSize.width - margin, margin))
        return CGPoint(x: x, y: y)
    }

    private func action(
        _ title: LocalizedStringKey,
        systemImage: String,
        identifier: String,
        isDestructive: Bool = false,
        perform: @escaping () -> Void
    ) -> some View {
        Button(action: perform) {
            VStack(spacing: 2) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .semibold))
                Text(title)
                    .font(theme.typography.text(.caption2, weight: .bold))
            }
            .foregroundStyle(isDestructive ? theme.palette.destructive.color : theme.palette.onSurface.color)
            .frame(minWidth: 56, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

//
//  StickerEditingView.swift
//  OshiCon
//

import SwiftUI

/// 手直し（C3・C4）。消す・戻すのブラシで切り抜いた形を直す。
///
/// - 1 本指で塗る。塗っている間は、指の下を左上の丸い虫めがねに映す
/// - 2 本指で拡大・移動する。拡大の割合を右上に出す
/// - 戻すときは、元の写真を薄く見せる（「元の写真」で切り替える）
/// - 地（市松・明・暗）を切り替えて、ふちの残りを確かめる
///
/// 塗る面は読み上げから外す（ブラシは指でなぞる操作なので、読み上げでは自動で切り抜いた形のまま「次へ」で仕上げに進む）。
struct StickerEditingView: View {
    let model: StickerMakerModel

    @Environment(\.appTheme) private var theme
    @Environment(\.displayScale) private var displayScale
    /// 決まった拡大と移動（2 本指の操作を終えたとき）。
    @State private var zoom: CGFloat = 1
    @State private var pan = CGSize.zero
    /// 2 本指の操作の途中の拡大と移動。
    @State private var liveScale: CGFloat = 1
    @State private var liveTranslation = CGSize.zero

    /// 虫めがねの大きさ（pt）と倍率（今の見え方に対する倍）。
    private static let loupeSize: CGFloat = 110
    private static let loupeMagnification: CGFloat = 2

    var body: some View {
        VStack(spacing: 12) {
            canvas
            tools
        }
    }

    // MARK: - 塗る面

    private var canvas: some View {
        GeometryReader { proxy in
            if let source = model.source {
                let imageSize = CGSize(width: source.image.width, height: source.image.height)
                let rect = StickerMakerFlow.imageRect(
                    imageSize: imageSize,
                    viewSize: proxy.size,
                    zoom: zoom * liveScale,
                    pan: CGSize(width: pan.width + liveTranslation.width, height: pan.height + liveTranslation.height)
                )
                ZStack(alignment: .topLeading) {
                    StickerEditingGround(ground: model.ground)
                    layers(source: source, rect: rect)
                    StickerTouchSurface(
                        onPaintBegan: { location in
                            let point = StickerMakerFlow.pixelPoint(location, imageRect: rect, imageSize: imageSize)
                            let pixelDiameter = StickerMakerFlow.brushPixelDiameter(
                                model.brushDiameter,
                                pointsPerPixel: rect.width / max(imageSize.width, 1)
                            )
                            model.beginStroke(at: point, pixelDiameter: pixelDiameter)
                        },
                        onPaintChanged: { location in
                            model.continueStroke(to: StickerMakerFlow.pixelPoint(location, imageRect: rect, imageSize: imageSize))
                        },
                        onPaintEnded: {
                            model.endStroke()
                        },
                        onPaintCancel: {
                            model.cancelStroke()
                        },
                        onZoom: { scale, translation, isEnded in
                            updateZoom(scale: scale, translation: translation, isEnded: isEnded, viewSize: proxy.size, imageSize: imageSize)
                        }
                    )
                    .accessibilityHidden(true)
                    if let touch = model.touchPoint {
                        loupe(source: source, rect: rect, imageSize: imageSize, touch: touch)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    Text(verbatim: "\(Int((zoom * liveScale * 100).rounded()))%")
                        .font(theme.typography.numeral(size: 12, weight: .bold, relativeTo: .caption))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.82), in: Capsule())
                        .padding(12)
                        .accessibilityHidden(true)
                }
                .overlay(alignment: .bottom) {
                    if model.brushMode == .restore, model.showsOriginal {
                        Text("薄く見えている所を塗ると、元の写真から戻ります")
                            .font(theme.typography.text(.caption, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.black.opacity(0.86), in: Capsule())
                            .padding(12)
                            .allowsHitTesting(false)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(theme.palette.outlineVariant.color, lineWidth: 0.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("切り抜いた形"))
        .accessibilityIdentifier("stickerMaker.canvas")
    }

    /// 元の写真（戻すときは薄く）と、今の形で切り抜いた写真。
    @ViewBuilder private func layers(source: StickerSource, rect: CGRect) -> some View {
        let picture = Image(decorative: source.image, scale: 1)
        ZStack(alignment: .topLeading) {
            if model.brushMode == .restore, model.showsOriginal {
                picture
                    .resizable()
                    .frame(width: rect.width, height: rect.height)
                    .opacity(StickerMakerFlow.originalOpacity)
            }
            if let mask = model.maskImage {
                picture
                    .resizable()
                    .frame(width: rect.width, height: rect.height)
                    .mask {
                        Image(decorative: mask, scale: 1)
                            .resizable()
                            .luminanceToAlpha()
                    }
            }
        }
        .offset(x: rect.minX, y: rect.minY)
        .allowsHitTesting(false)
    }

    /// 指の下を、左上の丸い虫めがねに拡大して映す。指が左上にあるときは右上に出す。
    private func loupe(source: StickerSource, rect: CGRect, imageSize: CGSize, touch: CGPoint) -> some View {
        let scale = rect.width / max(imageSize.width, 1)
        let size = Self.loupeSize
        let magnified = CGRect(
            x: rect.minX * Self.loupeMagnification,
            y: rect.minY * Self.loupeMagnification,
            width: rect.width * Self.loupeMagnification,
            height: rect.height * Self.loupeMagnification
        )
        let touchInView = CGPoint(x: rect.minX + touch.x * scale, y: rect.minY + touch.y * scale)
        let isTouchNearCorner = touchInView.x < size + 24 && touchInView.y < size + 24
        // 虫めがねの中心に指の下が来るよう、拡大した写真をずらす
        let shifted = magnified.offsetBy(
            dx: size / 2 - touchInView.x * Self.loupeMagnification,
            dy: size / 2 - touchInView.y * Self.loupeMagnification
        )
        let diameter = model.brushDiameter * Self.loupeMagnification
        return ZStack(alignment: .topLeading) {
            StickerEditingGround(ground: model.ground)
            layers(source: source, rect: shifted)
            Circle()
                .strokeBorder(.white, lineWidth: 2)
                .shadow(color: .black.opacity(0.5), radius: 1)
                .frame(width: diameter, height: diameter)
                .position(x: size / 2, y: size / 2)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.white, lineWidth: 3))
        .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: isTouchNearCorner ? .topTrailing : .topLeading)
        .allowsHitTesting(false)
    }

    private func updateZoom(scale: CGFloat, translation: CGSize, isEnded: Bool, viewSize: CGSize, imageSize: CGSize) {
        guard isEnded else {
            liveScale = StickerMakerFlow.zoom(zoom * scale) / zoom
            liveTranslation = translation
            return
        }
        zoom = StickerMakerFlow.zoom(zoom * scale)
        let moved = CGSize(width: pan.width + translation.width, height: pan.height + translation.height)
        // 収めた位置を覚える（写真が枠から離れすぎないように）
        let rect = StickerMakerFlow.imageRect(imageSize: imageSize, viewSize: viewSize, zoom: zoom, pan: moved)
        let centered = StickerMakerFlow.imageRect(imageSize: imageSize, viewSize: viewSize, zoom: zoom, pan: .zero)
        pan = zoom <= 1 ? .zero : CGSize(width: rect.minX - centered.minX, height: rect.minY - centered.minY)
        liveScale = 1
        liveTranslation = .zero
    }

    // MARK: - 道具

    private var tools: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                toolButton("消す", systemImage: "eraser", isOn: model.brushMode == .erase, identifier: "stickerMaker.erase") {
                    model.brushMode = .erase
                }
                toolButton("戻す", systemImage: "paintbrush.pointed", isOn: model.brushMode == .restore, identifier: "stickerMaker.restore") {
                    model.brushMode = .restore
                }
                toolButton("自動の形に戻す", systemImage: "sparkles", isOn: false, identifier: "stickerMaker.reset") {
                    model.resetToAutomatic()
                }
                .disabled(model.subjects == nil)
            }
            HStack(spacing: 10) {
                Circle()
                    .strokeBorder(theme.palette.onSurface.color, lineWidth: 2)
                    .frame(width: min(model.brushDiameter, 30), height: min(model.brushDiameter, 30))
                    .frame(width: 30)
                    .accessibilityHidden(true)
                Text("太さ")
                    .font(theme.typography.text(.footnote, weight: .bold))
                Slider(
                    value: Binding { model.brushDiameter } set: { model.brushDiameter = $0 },
                    in: StickerMakerFlow.brushDiameterRange
                )
                .accessibilityIdentifier("stickerMaker.brushSize")
                Text(verbatim: "\(Int(model.brushDiameter.rounded()))")
                    .font(theme.typography.numeral(size: 13, weight: .bold, relativeTo: .footnote))
                    .frame(minWidth: 26, alignment: .trailing)
                    .accessibilityHidden(true)
            }
            HStack(spacing: 10) {
                Text("地")
                    .font(theme.typography.text(.footnote, weight: .bold))
                Picker("地", selection: Binding { model.ground } set: { model.ground = $0 }) {
                    Text("市松").tag(StickerMakerFlow.Ground.checker)
                    Text("明").tag(StickerMakerFlow.Ground.light)
                    Text("暗").tag(StickerMakerFlow.Ground.dark)
                }
                .pickerStyle(.segmented)
                .fixedSize()
                .accessibilityIdentifier("stickerMaker.ground")
                Spacer(minLength: 0)
                if model.brushMode == .restore {
                    Toggle(isOn: Binding { model.showsOriginal } set: { model.showsOriginal = $0 }) {
                        Text("元の写真")
                            .font(theme.typography.text(.caption, weight: .bold))
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .fixedSize()
                    .accessibilityIdentifier("stickerMaker.showsOriginal")
                } else {
                    Label("2 本指で拡大", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(theme.typography.text(.caption2))
                        .foregroundStyle(theme.palette.onSurfaceVariant.color)
                        .lineLimit(2)
                }
            }
        }
    }

    private func toolButton(
        _ title: LocalizedStringKey,
        systemImage: String,
        isOn: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(theme.typography.text(.footnote, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .foregroundStyle(isOn ? theme.palette.onBrand.color : theme.palette.onSurface.color)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isOn ? theme.palette.brand.color : theme.palette.surface.color, in: Capsule())
                .overlay(Capsule().strokeBorder(theme.palette.outlineVariant.color, lineWidth: isOn ? 0 : 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// 手直しの地（市松・明・暗）。
struct StickerEditingGround: View {
    let ground: StickerMakerFlow.Ground

    var body: some View {
        switch ground {
        case .checker:
            Canvas { context, size in
                let cell: CGFloat = 12
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                var path = Path()
                var row = 0
                var y: CGFloat = 0
                while y < size.height {
                    var x: CGFloat = row.isMultiple(of: 2) ? 0 : cell
                    while x < size.width {
                        path.addRect(CGRect(x: x, y: y, width: cell, height: cell))
                        x += cell * 2
                    }
                    y += cell
                    row += 1
                }
                context.fill(path, with: .color(Color(red: 0.75, green: 0.72, blue: 0.74)))
            }
        case .light:
            Color.white
        case .dark:
            Color(red: 0.07, green: 0.05, blue: 0.07)
        }
    }
}

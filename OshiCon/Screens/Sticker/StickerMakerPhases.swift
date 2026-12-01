//
//  StickerMakerPhases.swift
//  OshiCon
//

import SwiftUI

/// 作る画面の写真の枠（角の丸い枠）。中身の大きさで枠を広げない（写真を `scaledToFill` で敷いても、枠は残りの場所に収める）。
private struct StickerPhotoFrame<Content: View>: View {
    @ViewBuilder var content: () -> Content

    @Environment(\.appTheme) private var theme

    var body: some View {
        Color.clear
            .overlay {
                content()
            }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .background(theme.palette.surfaceContainer.color)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(theme.palette.outlineVariant.color, lineWidth: 0.5))
    }
}

/// 写真の上に重ねる、黒い地に白い文字の札。
private struct StickerPhotoPill<Leading: View>: View {
    let text: LocalizedStringKey
    @ViewBuilder var leading: () -> Leading

    @Environment(\.appTheme) private var theme

    var body: some View {
        HStack(spacing: 8) {
            leading()
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(theme.typography.text(.footnote, weight: .bold))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color.black.opacity(0.85), in: Capsule())
        .padding(12)
    }
}

// MARK: - 切り抜く（C1）

/// 写真から被写体を探している間。写真を出して、探していることと、きれいに切り抜けるこつを出す。
struct StickerDetectingView: View {
    let photo: CGImage?
    let onRepick: () -> Void

    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShimmering = false

    var body: some View {
        VStack(spacing: 14) {
            StickerPhotoFrame {
                ZStack(alignment: .bottom) {
                    if let photo {
                        Image(decorative: photo, scale: 1)
                            .resizable()
                            .scaledToFit()
                            .overlay {
                                // 探している間、写真の上を光が流れる
                                LinearGradient(
                                    colors: [.clear, .white.opacity(0.45), theme.palette.brand.color.opacity(0.25), .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                .rotationEffect(.degrees(25))
                                .offset(x: isShimmering ? 300 : -300)
                                .blendMode(.plusLighter)
                                .allowsHitTesting(false)
                            }
                            .clipped()
                            .accessibilityHidden(true)
                    }
                    StickerPhotoPill(text: "ステッカーにできるものを探しています") {
                        ProgressView()
                            .tint(.white)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("stickerMaker.detecting")
                }
            }
            tips
            Button("写真を選び直す", action: onRepick)
                .font(theme.typography.text(.subheadline, weight: .bold))
                .accessibilityIdentifier("stickerMaker.repick")
        }
        .onAppear {
            guard !reduceMotion else {
                return
            }
            withAnimation(.linear(duration: 1.6).repeatForever(autoreverses: false)) {
                isShimmering = true
            }
        }
    }

    private var tips: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("きれいに切り抜けるこつ", systemImage: "sparkle")
                .font(theme.typography.text(.footnote, weight: .bold))
                .labelStyle(StickerTipLabelStyle())
            StickerTipList(tips: [
                "無地の布や壁の前で撮ると、ふちまでくっきり分かれます",
                "ぬいやグッズが、写真の 3 分の 1 より大きく写るように",
                "明るい所で、影を少なく"
            ])
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.surface.color, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(theme.palette.outlineVariant.color, lineWidth: 0.5))
    }
}

/// こつの見出しの印をアクセントの色にする。
private struct StickerTipLabelStyle: LabelStyle {
    @Environment(\.appTheme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
                .foregroundStyle(theme.palette.brand.color)
            configuration.title
        }
    }
}

/// こつの箇条書き。
private struct StickerTipList: View {
    let tips: [LocalizedStringKey]

    @Environment(\.appTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(tips.enumerated()), id: \.offset) { _, tip in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: "・")
                        .accessibilityHidden(true)
                    Text(tip)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(theme.typography.text(.caption))
        .foregroundStyle(theme.palette.onSurfaceVariant.color)
    }
}

// MARK: - 被写体が複数（C2）

/// 被写体が複数見つかったとき、ステッカーにするものを選ぶ。選んだものを白く光らせ、ほかを暗くする。
/// 読み上げでは、被写体ごとのボタンで選ぶ・外す。
struct StickerSubjectSelectionView: View {
    let model: StickerMakerModel

    @Environment(\.appTheme) private var theme

    var body: some View {
        VStack(spacing: 14) {
            StickerPhotoFrame {
                if let source = model.source, let subjects = model.subjects {
                    GeometryReader { proxy in
                        let imageSize = CGSize(width: source.image.width, height: source.image.height)
                        let rect = StickerMakerFlow.imageRect(imageSize: imageSize, viewSize: proxy.size, zoom: 1, pan: .zero)
                        ZStack(alignment: .topLeading) {
                            photoLayers(source: source, rect: rect)
                            ForEach(0..<subjects.count, id: \.self) { index in
                                subjectButton(index: index, subjects: subjects, rect: rect, imageSize: imageSize)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            let point = StickerMakerFlow.pixelPoint(location, imageRect: rect, imageSize: imageSize)
                            let tolerance = StickerMakerFlow.tapTolerance * imageSize.width / max(rect.width, 1)
                            model.toggleSubject(at: point, tolerance: tolerance)
                        }
                    }
                    .overlay(alignment: .top) {
                        StickerPhotoPill(text: "\(subjects.count) つ見つかりました。ステッカーにするものをタップ") {
                            Image(systemName: "hand.tap")
                        }
                        .allowsHitTesting(false)
                    }
                }
            }
            HStack(spacing: 10) {
                Button("すべて選ぶ") {
                    model.selectAll()
                }
                .buttonStyle(StickerWideButtonStyle(isProminent: false))
                .accessibilityIdentifier("stickerMaker.selectAll")
                Button("\(model.selectedCount) つで作る") {
                    model.startEditing()
                }
                .buttonStyle(StickerWideButtonStyle(isProminent: true))
                .disabled(model.selectedCount == 0)
                .accessibilityIdentifier("stickerMaker.makeSelected")
            }
            Text("選んだものを 1 枚のステッカーにします。別々のステッカーにするときは、1 つずつ作ります")
                .font(theme.typography.text(.caption))
                .foregroundStyle(theme.palette.onSurfaceVariant.color)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("見つからないものは、ブラシで塗って作る") {
                model.startBrushOnly()
            }
            .font(theme.typography.text(.subheadline, weight: .bold))
            .accessibilityIdentifier("stickerMaker.brushOnly")
        }
    }

    @ViewBuilder private func photoLayers(source: StickerSource, rect: CGRect) -> some View {
        let picture = Image(decorative: source.image, scale: 1)
        ZStack(alignment: .topLeading) {
            picture
                .resizable()
                .frame(width: rect.width, height: rect.height)
            Color.black.opacity(0.58)
                .frame(width: rect.width, height: rect.height)
            ForEach(Array(model.subjectMaskImages.enumerated()), id: \.offset) { index, mask in
                let isSelected = model.selection.contains(index)
                picture
                    .resizable()
                    .frame(width: rect.width, height: rect.height)
                    .mask {
                        Image(decorative: mask, scale: 1)
                            .resizable()
                            .luminanceToAlpha()
                    }
                    .opacity(isSelected ? 1 : 0.7)
                    .shadow(color: .white.opacity(isSelected ? 1 : 0.7), radius: isSelected ? 2 : 1)
                    .shadow(color: isSelected ? theme.palette.brand.color.opacity(0.9) : .clear, radius: 8)
            }
        }
        .offset(x: rect.minX, y: rect.minY)
        .accessibilityHidden(true)
    }

    /// 被写体の右上の印と、読み上げのボタン。
    private func subjectButton(index: Int, subjects: StickerSubjects, rect: CGRect, imageSize: CGSize) -> some View {
        let bounds = subjects.masks[index].bounds(threshold: StickerSubjects.hitThreshold)?.rect ?? .zero
        let scale = rect.width / max(imageSize.width, 1)
        let frame = CGRect(
            x: rect.minX + bounds.minX * scale,
            y: rect.minY + bounds.minY * scale,
            width: bounds.width * scale,
            height: bounds.height * scale
        )
        let isSelected = model.selection.contains(index)
        return ZStack(alignment: .topTrailing) {
            Color.clear
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 26, weight: .bold))
                .symbolRenderingMode(.palette)
                .foregroundStyle(
                    isSelected ? theme.palette.onBrand.color : .white,
                    isSelected ? theme.palette.brand.color : .black.opacity(0.4)
                )
                .background(Circle().fill(.white).padding(-1.5))
                .offset(x: 8, y: -8)
        }
        .frame(width: frame.width, height: frame.height)
        .offset(x: frame.minX, y: frame.minY)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("被写体 \(index + 1)"))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction {
            model.toggleSubject(index)
        }
        .accessibilityIdentifier("stickerMaker.subject")
    }
}

// MARK: - 切り抜けなかった（C6）

/// 被写体が見つからない・探せない（端末が対応していない）とき。写真を選び直すか、ブラシで塗って作る。
struct StickerFailedView: View {
    let photo: CGImage?
    /// ブラシで塗って作れるか（写真を読めたか）。
    let canBrush: Bool
    let onRepick: () -> Void
    let onBrush: () -> Void

    @Environment(\.appTheme) private var theme

    var body: some View {
        ZStack(alignment: .bottom) {
            StickerPhotoFrame {
                if let photo {
                    Image(decorative: photo, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .blur(radius: 7)
                        .brightness(-0.25)
                        .saturation(0.6)
                        .clipped()
                        .accessibilityHidden(true)
                }
            }
            card
                .padding(.bottom, 4)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "questionmark.circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(theme.palette.onBrandContainer.color)
                    .frame(width: 40, height: 40)
                    .background(theme.palette.brandContainer.color, in: Circle())
                    .accessibilityHidden(true)
                Text("切り抜けませんでした")
                    .font(theme.typography.text(.headline, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("stickerMaker.failed")
            }
            Text("写真の中に、ステッカーにできるものを見つけられませんでした。別の写真を選ぶか、残したい所をブラシで塗って作れます。")
                .font(theme.typography.text(.footnote))
                .foregroundStyle(theme.palette.onSurfaceVariant.color)
                .fixedSize(horizontal: false, vertical: true)
            StickerTipList(tips: ["無地の布や壁の前で、明るく撮った写真", "ぬいやグッズが大きく写った写真", "ぼやけていない写真"])
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.palette.surfaceContainer.color, in: RoundedRectangle(cornerRadius: 14))
            Button("写真を選び直す", action: onRepick)
                .buttonStyle(StickerWideButtonStyle(isProminent: true))
                .accessibilityIdentifier("stickerMaker.repick")
            if canBrush {
                Button(action: onBrush) {
                    Label("ブラシで塗って作る", systemImage: "paintbrush.pointed")
                }
                .buttonStyle(StickerWideButtonStyle(isProminent: false))
                .accessibilityIdentifier("stickerMaker.brushOnly")
            }
        }
        .padding(18)
        .background(theme.palette.surface.color, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(theme.palette.outlineVariant.color, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.3), radius: 15, y: 6)
    }
}

/// 作る画面の幅いっぱいのボタン。
struct StickerWideButtonStyle: ButtonStyle {
    let isProminent: Bool

    @Environment(\.appTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(theme.typography.text(.subheadline, weight: .bold))
            .foregroundStyle(isProminent ? theme.palette.onBrand.color : theme.palette.brand.color)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(isProminent ? theme.palette.brand.color : theme.palette.surface.color, in: Capsule())
            .overlay(Capsule().strokeBorder(theme.palette.brand.color, lineWidth: isProminent ? 0 : 1.5))
            .opacity(configuration.isPressed ? 0.75 : (isEnabled ? 1 : 0.4))
    }
}

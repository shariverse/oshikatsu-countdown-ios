//
//  AppearanceDecorationSettings.swift
//  OshiCon
//

import SwiftUI

/// 着せ替えの画面（`AppearanceSettingsScreen`）の「飾り」のタブの中身。設定のトレー（`AppearanceEditorTray`）に置く。
///
/// - 飾りの ON/OFF と、形の選択（丸・ハート・星・缶バッジ・チェキ）、並べ方の切り替え（ならべる・ちらす）、濃さ・量のスライダー（`OshiPhotoDecorationStyle`）。
///   飾りが OFF のときも値は見せ、押せなくする
/// - 飾りに出す推し（推しごとの切り替え。丸い写真と名前を横に並べる）。推しがいなければ出さない
struct AppearanceDecorationSettings: View {
    /// 登録した推し（推しの並び）。
    let oshis: [Oshi]

    @Environment(AppearanceStore.self) private var store
    @Environment(\.appTheme) private var theme

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: $store.isDecorationEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("飾りを推しの写真にする")
                    Text("地のハートと十字の代わりに、推しの写真を並べます")
                        .font(theme.typography.text(.footnote))
                        .foregroundStyle(theme.palette.onSurfaceVariant.color)
                }
            }
            .accessibilityIdentifier("appearance.decorationToggle")
            Group {
                AppearanceDecorationShapePicker(
                    selection: $store.decorationShape,
                    sample: OshiPhotoDecoration(oshis: oshis, style: store.settings.decorationStyle).photos.first,
                    fallbackColor: oshis.first(where: store.settings.decorationStyle.includes)?.color ?? .defaultColor
                )
                AppearanceDecorationArrangementPicker(selection: $store.decorationArrangement)
                AppearanceSlider(
                    title: "飾りの濃さ",
                    value: $store.decorationOpacity,
                    range: OshiPhotoDecorationStyle.opacityRange,
                    minimumLabel: "薄い",
                    maximumLabel: "濃い",
                    identifier: "appearance.decorationOpacity"
                )
                AppearanceSlider(
                    title: "飾りの量",
                    value: $store.decorationAmount,
                    range: OshiPhotoDecorationStyle.amountRange,
                    minimumLabel: "少なめ",
                    maximumLabel: "埋め尽くす",
                    identifier: "appearance.decorationAmount"
                )
                oshiPicker
            }
            // 飾りが OFF でも値は残し、見せておく（ON にしたときの見た目が分かるように）
            .disabled(!store.isDecorationEnabled)
        }
    }

    /// 飾りに出す推し。登録した推しを推しの並びで横に並べ、推しごとに切り替える。推しがいなければ出さない。
    /// 写真の無い推しも選んでおける（写真を登録すると飾りに出る）。
    @ViewBuilder private var oshiPicker: some View {
        if !oshis.isEmpty {
            let existingIDs = Set(oshis.map(\.id))
            VStack(alignment: .leading, spacing: 8) {
                Text("飾りに出す推し")
                    .accessibilityAddTraits(.isHeader)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(Array(oshis.enumerated()), id: \.element.id) { index, oshi in
                            AppearanceDecorationOshiChip(
                                oshi: oshi,
                                isOn: Binding(
                                    get: { store.settings.decorationStyle.includes(oshi) },
                                    set: { store.setDecorationIncludes(oshi.id, $0, existingOshiIDs: existingIDs) }
                                ),
                                identifier: "appearance.decorationOshi.\(index)"
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
                Text("選んだ推しのうち、写真を登録した推しを順にくり返して並べます")
                    .font(theme.typography.text(.footnote))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
            }
        }
    }
}

/// 飾りの形の選択。形（丸・ハート・星・缶バッジ・チェキ）ごとに、見本の推しの写真をその形にした小さな絵と名前を横に並べる。
///
/// 見本は、飾りに出す推しのうち写真のある先頭の推しの写真（実際の飾りと同じ描き方。`OshiPhotoDecorationSprite`）。写真のある推しがいなければ推し色の 1 色。
/// 選んでいる形はアクセントの色の線と太字で示し、読み上げでは選んでいるかを伝える。大きな文字で並びきらなければ横に送る。
private struct AppearanceDecorationShapePicker: View {
    @Binding var selection: OshiPhotoDecorationShape
    /// 見本に使う推しの写真。無ければ `fallbackColor` の 1 色。
    let sample: OshiPhotoDecoration.Photo?
    let fallbackColor: OshiColor
    var photos = OshiPhotoLibrary.shared

    @Environment(\.appTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.isEnabled) private var isEnabled
    @State private var thumbnails: [OshiPhotoDecorationShape: CGImage] = [:]

    /// 選択肢 1 つの幅（pt）。文字の大きさの設定に合わせて広げる（並びきらなければ横に送る）。
    @ScaledMetric(relativeTo: .caption) private var optionWidth: CGFloat = 60
    /// 見本の形の枠の一辺（pt）。
    private static let thumbnailSlot: CGFloat = 30
    /// 見本を置く箱の高さ（pt）。
    private static let boxHeight: CGFloat = 48

    nonisolated private struct LoadRequest: Equatable, Sendable {
        let fileName: String?
        let color: OshiColor
        let ring: RGBColor
        let displayScale: CGFloat
    }

    var body: some View {
        let request = LoadRequest(
            fileName: sample?.fileName,
            color: sample?.color ?? fallbackColor,
            ring: (sample?.color ?? fallbackColor).text(in: theme).resolved(isDark: colorScheme == .dark),
            displayScale: displayScale
        )
        VStack(alignment: .leading, spacing: 8) {
            Text("飾りの形")
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(OshiPhotoDecorationShape.allCases) { shape in
                        option(shape)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .task(id: request) {
            let loaded = await Self.load(request, from: photos)
            guard !Task.isCancelled else {
                return
            }
            thumbnails = loaded
        }
    }

    private func option(_ shape: OshiPhotoDecorationShape) -> some View {
        let isSelected = selection == shape
        let box = RoundedRectangle(cornerRadius: 12)
        return Button {
            selection = shape
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    box.fill(theme.palette.background.color)
                    if let image = thumbnails[shape] {
                        let side = OshiPhotoDecorationSprite.drawingRect(
                            for: CGRect(x: 0, y: 0, width: Self.thumbnailSlot, height: Self.thumbnailSlot),
                            shape: shape
                        ).width
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: side, height: side)
                    }
                }
                .frame(height: Self.boxHeight)
                .overlay {
                    box.strokeBorder(
                        (isSelected ? theme.palette.brand : theme.palette.outlineVariant).color,
                        lineWidth: isSelected ? 2 : 1
                    )
                }
                // 長い訳（Photo instantanée など）は 2 行にする
                Text(verbatim: shape.title())
                    .font(theme.typography.text(.caption, weight: isSelected ? .bold : .regular))
                    .foregroundStyle((isSelected ? theme.palette.onSurface : theme.palette.onSurfaceVariant).color)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
            }
            .frame(width: optionWidth)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityLabel(Text(verbatim: shape.title()))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("appearance.decorationShape.\(shape.rawValue)")
    }

    /// 見本の写真（無ければ推し色の 1 色）を読み、形ごとの絵にする（メインの外）。
    private static func load(_ request: LoadRequest, from photos: OshiPhotoLibrary) async -> [OshiPhotoDecorationShape: CGImage] {
        let slotPixels = Int((thumbnailSlot * max(request.displayScale, 1)).rounded(.up))
        var source: CGImage?
        if let fileName = request.fileName {
            source = await photos.loadImage(fileName: fileName, maxPixelLength: slotPixels)
        }
        let photo = source ?? OshiPhotoDecorationSprite.solidImage(color: request.color.rgb, pixelLength: slotPixels)
        guard let photo else {
            return [:]
        }
        let tint = OshiPhotoDecorationSprite.Tint(ring: request.ring, heart: request.color.rgb)
        return await Self.makeThumbnails(from: photo, slotPixels: slotPixels, tint: tint)
    }

    @concurrent
    nonisolated private static func makeThumbnails(
        from photo: CGImage,
        slotPixels: Int,
        tint: OshiPhotoDecorationSprite.Tint
    ) async -> [OshiPhotoDecorationShape: CGImage] {
        var thumbnails: [OshiPhotoDecorationShape: CGImage] = [:]
        for shape in OshiPhotoDecorationShape.allCases {
            let length = Int((CGFloat(slotPixels) * (1 + 2 * OshiPhotoDecorationSprite.margin(of: shape))).rounded(.up))
            thumbnails[shape] = OshiPhotoDecorationSprite.image(from: photo, shape: shape, pixelLength: length, tint: tint)
        }
        return thumbnails
    }
}

/// 飾りの並べ方の切り替え（ならべる・ちらす）。名前の右に、選んでいるものをアクセントの塗りで示す切り替えを置く。
/// 幅が足りなければ（大きな文字・長い訳）、名前の下に置く。読み上げでは選んでいるかを伝える。
private struct AppearanceDecorationArrangementPicker: View {
    @Binding var selection: OshiPhotoDecorationArrangement

    @Environment(\.appTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                title
                Spacer(minLength: 0)
                segments
            }
            VStack(alignment: .leading, spacing: 8) {
                title
                segments
            }
        }
        .opacity(isEnabled ? 1 : 0.5)
    }

    private var title: some View {
        Text("並べ方")
            .accessibilityHidden(true)
    }

    private var segments: some View {
        HStack(spacing: 0) {
            ForEach(OshiPhotoDecorationArrangement.allCases) { arrangement in
                segment(arrangement)
            }
        }
        .padding(3)
        .background {
            Capsule()
                .fill(theme.palette.background.color)
            Capsule()
                .strokeBorder(theme.palette.outlineVariant.color)
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("並べ方")
    }

    private func segment(_ arrangement: OshiPhotoDecorationArrangement) -> some View {
        let isSelected = selection == arrangement
        return Button {
            selection = arrangement
        } label: {
            Text(verbatim: arrangement.title())
                .font(theme.typography.text(.footnote, weight: isSelected ? .bold : .regular))
                .foregroundStyle((isSelected ? theme.palette.onBrand : theme.palette.onSurfaceVariant).color)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(minWidth: 44, minHeight: 38)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(theme.palette.brand.color)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: arrangement.title()))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("appearance.decorationArrangement.\(arrangement.rawValue)")
    }
}

/// 飾りに出す推しの切り替えの 1 人分。丸い写真（無ければ頭文字）の下に名前を置き、押すと出す・出さないを切り替える。
///
/// 出す推しは推し色の印を付け、出さない推しは薄くする。写真の無い推しには「写真がありません」を添える。
/// 読み上げと UI テストには、名前の付いたスイッチとして見せる。
private struct AppearanceDecorationOshiChip: View {
    let oshi: Oshi
    @Binding var isOn: Bool
    let identifier: String

    @Environment(\.appTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    /// 名前の幅（pt）。長い名前は 1 行に切り詰める。文字の大きさの設定に合わせて広げる。
    @ScaledMetric(relativeTo: .caption) private var labelWidth: CGFloat = 72

    private static let avatarSize: CGFloat = 44

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            VStack(spacing: 4) {
                OshiPhotoAvatar(oshi: oshi, size: Self.avatarSize)
                    .overlay(alignment: .bottomTrailing) {
                        if isOn {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(theme.palette.onBrand.color, theme.palette.brand.color)
                                .offset(x: 3, y: 3)
                        }
                    }
                    .opacity(isOn ? 1 : 0.4)
                Text(verbatim: oshi.name)
                    .font(theme.typography.text(.caption, weight: isOn ? .bold : .regular))
                    .foregroundStyle(theme.palette.onSurface.color)
                    .lineLimit(1)
                if oshi.photoFileName == nil {
                    Text("写真がありません")
                        .font(theme.typography.text(.caption2))
                        .foregroundStyle(theme.palette.onSurfaceVariant.color)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(width: labelWidth)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) {
                Text(verbatim: oshi.name)
                if oshi.photoFileName == nil {
                    Text("写真がありません")
                }
            }
            .accessibilityIdentifier(identifier)
        }
    }
}

#Preview("飾り") {
    AppearanceDecorationSettings(oshis: [
        Oshi(name: "ミナト", color: .navy),
        Oshi(name: "LUMINA", color: .pink)
    ])
    .padding()
    .environment(AppearanceStore.volatile(
        suiteName: "jp.shilokuma.OshiCon.PreviewAppearance",
        directory: FileManager.default.temporaryDirectory.appending(path: "PreviewAppearancePhotos", directoryHint: .isDirectory)
    ))
}

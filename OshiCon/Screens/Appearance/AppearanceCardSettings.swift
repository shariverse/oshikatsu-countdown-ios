//
//  AppearanceCardSettings.swift
//  OshiCon
//

import SwiftUI

/// 着せ替えの画面（`AppearanceSettingsScreen`）の「カード」のタブの中身。設定のトレー（`AppearanceEditorTray`）に置く。
///
/// - ホームの先頭の予定のカードの見た目（推し色・ガラス・推しの写真）を、小さな見本つきの 3 つのボタンから選ぶ
/// - 透け具合のスライダー（ガラスのカードと、透かした一覧のカードに効く）。透かすものが無いときも値は見せ、押せなくする
/// - 一覧のカードも透かすかのスイッチ
/// - 文字の後ろを自動で濃くすることと、推しの写真の無い予定は推し色で出すことの注記
struct AppearanceCardSettings: View {
    /// 登録した推し（推しの並び）。見た目の見本の色と写真に使う。
    let oshis: [Oshi]

    @Environment(AppearanceStore.self) private var store
    @Environment(\.appTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        @Bindable var store = store
        let style = store.settings.cardStyle
        VStack(alignment: .leading, spacing: 14) {
            lookPicker(selection: style.look, transparency: style.transparency)
            AppearanceSlider(
                title: "透け具合",
                value: $store.cardTransparency,
                range: AppearanceCardStyle.transparencyRange,
                minimumLabel: "透けない",
                maximumLabel: "よく透ける",
                identifier: "appearance.cardTransparency"
            )
            // 透かすもの（ガラスのカード・透かした一覧のカード）が無いときも値は残し、見せておく
            .disabled(!style.usesTransparency)
            Toggle(isOn: $store.isCardListTranslucent) {
                Text("一覧のカードも透かす")
            }
            .accessibilityIdentifier("appearance.cardListToggle")
            VStack(alignment: .leading, spacing: 4) {
                Text("透かしても、文字の後ろは自動で濃くして読みやすさを保ちます")
                if style.look == .oshiPhoto {
                    Text("推しの写真の無い予定は、推し色で出します")
                }
            }
            .font(theme.typography.text(.footnote))
            .foregroundStyle(theme.palette.onSurfaceVariant.color)
        }
    }

    /// 見本に使う推し。写真のある推しがいればその推し（推しの並びのいちばん上から）、いなければ 1 位の推し。
    private var sampleOshi: Oshi? {
        oshis.first { $0.photoFileName != nil } ?? oshis.first
    }

    /// 見た目の 3 つのボタン。ふつうは横に並べ、アクセシビリティの大きな文字では縦に並べる。
    @ViewBuilder
    private func lookPicker(selection: AppearanceCardLook, transparency: Double) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout {
            ForEach(AppearanceCardLook.allCases) { look in
                AppearanceCardLookChoice(
                    look: look,
                    oshi: sampleOshi,
                    transparency: transparency,
                    isSelected: selection == look,
                    isStacked: dynamicTypeSize.isAccessibilitySize
                ) {
                    store.cardLook = look
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// カードの見た目の 1 つ分。小さな見本の下（大きな文字では右）に名前を置き、押すとその見た目を選ぶ。選んでいる見た目はアクセントの線で囲む。
private struct AppearanceCardLookChoice: View {
    let look: AppearanceCardLook
    let oshi: Oshi?
    let transparency: Double
    let isSelected: Bool
    /// 縦に並べるか（アクセシビリティの大きな文字）。見本を左、名前を右に置く。
    let isStacked: Bool
    let action: () -> Void

    @Environment(\.appTheme) private var theme
    @Environment(\.locale) private var locale

    /// 見本の高さ（pt）。
    private static let sampleHeight: CGFloat = 60
    /// 縦に並べるときの見本の幅（pt）。
    private static let stackedSampleWidth: CGFloat = 96
    /// 見本の角の丸み（pt）。
    private static let cornerRadius: CGFloat = 12
    /// ガラスの見本の後ろのぼかし（pt）。見本はホームのカードの 5 分の 1 ほどの大きさなので、ホームのぼかし（`glassBlurRadius`）もその割合にする。
    private static let glassBlurRadius = AppearanceCardContrast.glassBlurRadius / 5

    var body: some View {
        Button(action: action) {
            let title = Text(verbatim: look.title(locale: locale))
                .font(theme.typography.text(.caption, weight: isSelected ? .bold : .regular))
                .foregroundStyle((isSelected ? theme.palette.brand : theme.palette.onSurfaceVariant).color)
            if isStacked {
                HStack(spacing: 12) {
                    sample
                        .frame(width: Self.stackedSampleWidth)
                    title
                    Spacer(minLength: 0)
                }
            } else {
                VStack(spacing: 4) {
                    sample
                    title
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("appearance.cardLook.\(look.rawValue)")
    }

    private var color: OshiColor {
        oshi?.color ?? .defaultColor
    }

    /// 見た目の小さな見本。残り日数に見立てた数字を白で置く。
    private var sample: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)
        return ZStack {
            switch look {
            case .oshiColor:
                color.fill
                number
            case .glass:
                // 後ろに写真（無ければテーマの模様）を置き、内側だけを、同じ写真をぼかしてガラスのカードの塗りを重ねたものにする
                photoOrPattern
                ZStack {
                    photoOrPattern
                        .blur(radius: Self.glassBlurRadius, opaque: true)
                    color.fill
                        .opacity(AppearanceCardContrast.glassFillOpacity(transparency: transparency))
                    Color.black
                        .opacity(AppearanceCardContrast.glassShadeOpacity(color: color, transparency: transparency))
                }
                .mask {
                    RoundedRectangle(cornerRadius: 8)
                        .padding(7)
                }
                number
            case .oshiPhoto:
                photoOrPattern
                LinearGradient(
                    colors: AppearanceCardContrast.photoShadeStops.map { AppearanceCardContrast.photoShadeColor.color.opacity($0) },
                    startPoint: .top,
                    endPoint: .bottom
                )
                number
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
            }
        }
        .frame(height: Self.sampleHeight)
        .frame(maxWidth: .infinity)
        .clipShape(shape)
        .overlay {
            if isSelected {
                shape.strokeBorder(theme.palette.brand.color, lineWidth: 2)
            } else {
                shape.strokeBorder(theme.palette.outlineVariant.color)
            }
        }
        // 見本の中の数字は文字の大きさの設定で変えない（見本の枠に収める）
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
    }

    /// 推しの写真（無ければ推し色の模様）。
    @ViewBuilder private var photoOrPattern: some View {
        ThemePhotoPlaceholder(color: color)
        if let oshi, oshi.photoFileName != nil {
            AppearanceCardOshiPhoto(oshi: oshi)
        }
    }

    private var number: some View {
        Text(verbatim: "12")
            .font(theme.typography.numeral(size: 22, relativeTo: .title2))
            .foregroundStyle(color.onFill)
    }
}

#Preview("カード") {
    AppearanceCardSettings(oshis: [
        Oshi(name: "LUMINA", color: .pink),
        Oshi(name: "ミナト", color: .navy)
    ])
    .padding()
    .environment(AppearanceStore.volatile(
        suiteName: "jp.shilokuma.OshiCon.PreviewAppearance",
        directory: FileManager.default.temporaryDirectory.appending(path: "PreviewAppearancePhotos", directoryHint: .isDirectory)
    ))
}

#Preview("カード（大きな文字・ダーク）") {
    AppearanceCardSettings(oshis: [Oshi(name: "LUMINA", color: .pink)])
        .padding()
        .environment(AppearanceStore.volatile(
            suiteName: "jp.shilokuma.OshiCon.PreviewAppearance",
            directory: FileManager.default.temporaryDirectory.appending(path: "PreviewAppearancePhotos", directoryHint: .isDirectory)
        ))
        .dynamicTypeSize(.accessibility3)
        .preferredColorScheme(.dark)
}

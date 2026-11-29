//
//  AppearanceCardStyle.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 着せ替えのホームの先頭の予定のカード（チケット）の見た目。着せ替えの画面の「カード」のタブで選ぶ。
nonisolated enum AppearanceCardLook: String, CaseIterable, Identifiable, Sendable {
    /// 推し色の塗り（今までの見た目。既定）。
    case oshiColor
    /// 推し色の塗りを半透明にして、後ろの背景の写真・飾りを透かす。透け具合はスライダーで変える。
    case glass
    /// その予定の推しの写真をカードの地に敷き、暗いグラデーションを重ねる（チェキは載せない）。
    case oshiPhoto

    var id: Self {
        self
    }

    /// 名前（`推し色`・`ガラス`・`推しの写真`）。
    func title(locale: Locale = .app) -> String {
        switch self {
        case .oshiColor:
            String(localized: LocalizedStringResource("推し色", locale: locale))
        case .glass:
            String(localized: LocalizedStringResource("ガラス", locale: locale))
        case .oshiPhoto:
            String(localized: LocalizedStringResource("推しの写真", locale: locale))
        }
    }

    /// 推し `oshi` の予定のカードで実際に使う見た目。推しの写真は、推しがいない・写真の無い予定では推し色に戻す。
    func resolved(for oshi: Oshi?) -> Self {
        guard self == .oshiPhoto, oshi?.photoFileName == nil else {
            return self
        }
        return .oshiColor
    }
}

/// 着せ替えのカードの見た目（`AppearanceSettings.cardStyle`）。先頭の予定のカードの見た目・透け具合・一覧のカードを透かすか。
///
/// 効くのはホーム（と着せ替えの見本・全画面の試着）だけ。予定の詳細・シェアのカード・ウィジェットは変えない。
/// 透け具合はガラスのカードと、透かした一覧のカードの両方に効く。文字の後ろは、透け具合によらず読める濃さにする（`AppearanceCardContrast`）。
nonisolated struct AppearanceCardStyle: Equatable, Sendable {
    /// 透け具合（スライダーの位置）の範囲。0 は透けない、1 はいちばん透ける。
    static let transparencyRange: ClosedRange<Double> = 0...1
    /// 透け具合の既定（デザイン案の 40%）。
    static let defaultTransparency = 0.4

    static let `default` = Self()

    /// 先頭の予定のカードの見た目。
    var look: AppearanceCardLook
    /// 透け具合（スライダーの位置）。範囲の外の値は範囲に収める。
    var transparency: Double {
        didSet {
            transparency = Self.clamped(transparency)
        }
    }
    /// ホームの予定の一覧のカード（「これからの予定」など）の地も透かすか。
    var isListTranslucent: Bool

    init(look: AppearanceCardLook = .oshiColor, transparency: Double = defaultTransparency, isListTranslucent: Bool = false) {
        self.look = look
        self.transparency = Self.clamped(transparency)
        self.isListTranslucent = isListTranslucent
    }

    /// 透け具合が効くか（ガラスのカードか、透かした一覧のカードがある）。効かないときは、着せ替えの画面のスライダーを押せなくする。
    var usesTransparency: Bool {
        look == .glass || isListTranslucent
    }

    /// 描くときの値。透かすものが無ければ透け具合を既定に戻す（設定に残っていても、標準の見た目と同じにする）。
    var rendered: Self {
        usesTransparency ? self : Self(look: look, isListTranslucent: false)
    }

    private static func clamped(_ value: Double) -> Double {
        value.isNaN ? defaultTransparency : min(max(value, transparencyRange.lowerBound), transparencyRange.upperBound)
    }
}

/// 着せ替えのカード（先頭の予定のカード・一覧のカード）の上の文字を読めるようにする規則。画面から切り離してテストする（`AppearanceCardContrastTests`）。
///
/// カードの後ろには、背景の写真・推しの丸い写真の飾り・テーマの地のどれもが来る（ガラスと一覧のカードは、それを小さくぼかして映す）。写真の色は決まらないので、
/// 後ろがどんな色（真っ白から真っ黒まで）でも、カードの上の文字が 4.5:1 以上になるようにする。
/// 地の色はどのチャンネルも後ろの色のチャンネルについて増える（減らない）ので、明るさ（相対輝度）がいちばん大きくなるのは後ろが白、
/// いちばん小さくなるのは後ろが黒のとき。両方で 4.5:1 以上で、文字より明るいか暗いかがそろっていれば、どの色の後ろでも 4.5:1 以上になる（`passes(text:on:)`）。
///
/// - ガラス: 後ろを白へ寄せてから、推し色の塗りを掛け合わせる（乗算。`glassGround`）。どのチャンネルも推し色の塗りより明るくならないので、
///   白い文字は推し色の塗りの上（4.5:1 以上。`PaletteContrastTests`）と同じかそれ以上のコントラストになる。黒は重ねない
/// - 推しの写真: 写真の上に暗いグラデーションを重ねる。デザインの濃さより、白い文字に要る濃さ（`photoShadeMinimum`）が濃ければそこまで濃くする
/// - 一覧のカード: カードの地の色の不透明度に下限（`minimumListSurfaceOpacity`）を付ける。推し色の残り日数は、カードの地の色の札に載せる（`HomeEventRow`）
nonisolated enum AppearanceCardContrast {
    /// 文字と地のコントラスト比の下限。
    static let minimumRatio = 4.5
    /// 後ろに来うる色の端。どちらでも 4.5:1 以上なら、その間のどの色でも 4.5:1 以上。
    static let backdropExtremes: [RGBColor] = [.white, .black]

    /// 透け具合がいちばん大きいときの、推し色の塗りを残す割合（ガラス）とカードの地の色の不透明度（一覧）。推し色が分かるだけ残す。
    static let minimumFillOpacity = 0.2
    /// ガラスのカードの後ろに掛けるぼかしの半径（pt。デザイン案の `backdrop-filter: blur(10px)`）。後ろの写真の色と形が分かる強さにとどめる。
    static let glassBlurRadius: CGFloat = 10
    /// 透かした一覧のカードの後ろに掛けるぼかしの半径（pt。デザイン案の `backdrop-filter: blur(12px)`）。
    static let listBlurRadius: CGFloat = 12
    /// ガラス・推しの写真のカードの札（「ピン留め」・予定の種類）の地に重ねる黒の不透明度。
    /// 推し色のカードは白を重ねるが、文字の後ろを明るくすると読みにくくなるので、透かす・写真を敷くカードでは黒を重ねる。
    static let darkTagPlateOpacity = 0.2
    /// 推しの写真の地に重ねるグラデーションの色（ほとんど黒の赤紫）。
    static let photoShadeColor = RGBColor(hex: 0x0A0408)
    /// 推しの写真の地のグラデーションの、デザインの濃さ（上・まん中・下）。下ほど濃い。
    static let photoShadeDesignStops: [Double] = [0.6, 0.3, 0.78]

    /// 透け具合 `transparency`（0〜1）のときの、塗り・地の色の不透明度（1 から `minimumFillOpacity` まで）。
    static func fillOpacity(transparency: Double) -> Double {
        let position = transparency.isNaN ? AppearanceCardStyle.defaultTransparency : min(max(transparency, 0), 1)
        return 1 - (1 - minimumFillOpacity) * position
    }

    // MARK: - 文字と地

    /// 文字 `text` が、地 `grounds` のどれにも 4.5:1 以上か。地がすべて文字より暗いか、すべて明るいか（後ろの色が間で変わっても、文字と同じ明るさを通らない）も確かめる。
    static func passes(text: RGBColor, on grounds: [RGBColor]) -> Bool {
        guard grounds.allSatisfy({ text.contrastRatio(with: $0) >= minimumRatio }) else {
            return false
        }
        let luminance = text.relativeLuminance
        return grounds.allSatisfy { $0.relativeLuminance <= luminance } || grounds.allSatisfy { $0.relativeLuminance >= luminance }
    }

    // MARK: - ガラス

    /// ガラスのカードで、後ろ（ぼかした地）に重ねる白の不透明度。後ろの色を白へ寄せる割合で、透け具合 0 で 1（推し色の塗りのまま）、
    /// いちばん透けて `minimumFillOpacity`（後ろが真っ黒でも推し色の塗りの明るさを 2 割残す）。
    static func glassLiftOpacity(transparency: Double) -> Double {
        fillOpacity(transparency: transparency)
    }

    /// 後ろの色 `backdrop` の上の、ガラスのカードの地の色。後ろを白へ `glassLiftOpacity` だけ寄せてから、推し色の塗りを掛け合わせる（乗算）。
    /// 推し色の色ガラス越しに後ろを見る形で、後ろの写真の明暗と色の違いを映したまま、どのチャンネルも推し色の塗りより明るくならない。
    static func glassGround(color: OshiColor, transparency: Double, backdrop: RGBColor) -> RGBColor {
        let lifted = backdrop.mixed(with: .white, fraction: glassLiftOpacity(transparency: transparency))
        let fill = color.rgb
        return RGBColor(red: fill.red * lifted.red, green: fill.green * lifted.green, blue: fill.blue * lifted.blue)
    }

    /// ガラスのカードの文字の後ろの色（後ろが白のときと黒のとき）。
    static func glassGrounds(color: OshiColor, transparency: Double) -> [RGBColor] {
        backdropExtremes.map { glassGround(color: color, transparency: transparency, backdrop: $0) }
    }

    // MARK: - 推しの写真

    /// 推しの写真の地で、白い文字が 4.5:1 以上になるいちばん薄いグラデーションの濃さ（写真が真っ白でも）。
    static var photoShadeMinimum: Double {
        smallestValue { opacity in
            passes(text: .white, on: photoGrounds(shade: opacity))
        }
    }

    /// 推しの写真の地に重ねるグラデーションの濃さ（上・まん中・下）。デザインの濃さ（`photoShadeDesignStops`）のうち、`photoShadeMinimum` より薄いところは下限まで濃くする。
    static var photoShadeStops: [Double] {
        let minimum = photoShadeMinimum
        return photoShadeDesignStops.map { max($0, minimum) }
    }

    /// 推しの写真の地の文字の後ろの色（写真が白のときと黒のとき）。
    static func photoGrounds(shade: Double) -> [RGBColor] {
        backdropExtremes.map { $0.mixed(with: photoShadeColor, fraction: shade) }
    }

    // MARK: - 一覧のカード

    /// 一覧のカードの地に直接書く文字の色（本文と補助テキスト）。推し色の残り日数はカードの地の色の札に載せるので入れない。
    static func listTextColors(in theme: AppTheme, isDark: Bool) -> [RGBColor] {
        [theme.palette.onSurface, theme.palette.onSurfaceVariant].map { $0.resolved(isDark: isDark) }
    }

    /// 一覧のカードの地の色（`surface`）の不透明度の下限。後ろがどんな色でも、本文と補助テキストが 4.5:1 以上になるいちばん薄い濃さ。
    static func minimumListSurfaceOpacity(in theme: AppTheme, isDark: Bool) -> Double {
        let texts = listTextColors(in: theme, isDark: isDark)
        return smallestValue { opacity in
            let grounds = listGrounds(surfaceOpacity: opacity, in: theme, isDark: isDark)
            return texts.allSatisfy { passes(text: $0, on: grounds) }
        }
    }

    /// 透かした一覧のカードの地の色の不透明度。透け具合の不透明度（`fillOpacity`）と、文字を読める下限の濃いほう。
    static func listSurfaceOpacity(transparency: Double, in theme: AppTheme, isDark: Bool) -> Double {
        max(fillOpacity(transparency: transparency), minimumListSurfaceOpacity(in: theme, isDark: isDark))
    }

    /// 一覧のカードの文字の後ろの色（後ろが白のときと黒のとき）。
    static func listGrounds(surfaceOpacity: Double, in theme: AppTheme, isDark: Bool) -> [RGBColor] {
        let surface = theme.palette.surface.resolved(isDark: isDark)
        return backdropExtremes.map { $0.mixed(with: surface, fraction: surfaceOpacity) }
    }

    // MARK: - 計算

    /// `passes` が true になるいちばん小さい値（0〜1。0.01 刻みに切り上げる）。`passes` は値が大きいほど true になりやすい前提。
    private static func smallestValue(where passes: (Double) -> Bool) -> Double {
        guard !passes(0) else {
            return 0
        }
        var low = 0.0
        var high = 1.0
        for _ in 0..<24 {
            let middle = (low + high) / 2
            if passes(middle) {
                high = middle
            } else {
                low = middle
            }
        }
        return min((high * 100).rounded(.up) / 100, 1)
    }
}

/// 推しの写真のカードで、写真をカードの地に敷く位置。カードを埋めるよう拡大し（足りない辺を合わせる）、横はまん中、縦は上から 22% の位置を合わせる
/// （推しの写真は顔がまん中より少し上に来ることが多い。デザイン案の `object-position: 50% 22%`）。
nonisolated enum AppearanceCardPhotoFraming {
    /// 縦に合わせる位置（0 は上の端、1 は下の端）。
    static let verticalAnchor: CGFloat = 0.22

    /// 大きさ `imageSize` の写真を、大きさ `container` のカードに敷くときの枠（カードの左上を原点とする）。
    static func frame(imageSize: CGSize, in container: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGRect(origin: .zero, size: container)
        }
        let scale = max(container.width / imageSize.width, container.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: (container.width - size.width) / 2,
            y: (container.height - size.height) * verticalAnchor,
            width: size.width,
            height: size.height
        )
    }
}

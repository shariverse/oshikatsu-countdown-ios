//
//  AppearancePreview.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 着せ替えの画面の試着（ホーム・予定の詳細・シェアのカードの見本）と、背景の写真を選ぶときの規則。画面から切り離してテストする。
///
/// 試着は Plus が使えるかにかかわらず、選んだ写真・ON/OFF・暗幕とぼかし・飾りをそのまま映す（実際のホームと詳細に効くかは `AppearanceRendering`）。
/// どの背景の写真（共通・推しごと）を敷くかは実際の画面と同じ規則で、ホームの見本は絞り込んでいる推し、予定の詳細とシェアのカードの見本はその予定の推しで決める。
nonisolated enum AppearancePreview {
    /// 見本に映す画面。着せ替えの画面と全画面の試着で、見本の下の切り替えから選ぶ。
    nonisolated enum Kind: String, CaseIterable, Identifiable, Sendable {
        /// ホーム（背景の写真と飾りが地に効く）。
        case home
        /// 予定の詳細（上の写真より下の地に効く）。
        case eventDetail
        /// シェアのカード（背景の写真だけが地に効く）。
        case share

        var id: Self {
            self
        }

        /// 切り替えに出す名前（`ホーム`・`予定の詳細`・`シェア`）。
        func title(locale: Locale = .app) -> String {
            switch self {
            case .home:
                String(localized: LocalizedStringResource("ホーム", locale: locale))
            case .eventDetail:
                String(localized: LocalizedStringResource("予定の詳細", locale: locale))
            case .share:
                String(localized: LocalizedStringResource("シェア", locale: locale))
            }
        }

        /// 見本の読み上げの名前（`ホームの見本`・`予定の詳細の見本`・`シェアのカードの見本`）。
        func accessibilityLabel(locale: Locale = .app) -> String {
            switch self {
            case .home:
                String(localized: LocalizedStringResource("ホームの見本", locale: locale))
            case .eventDetail:
                String(localized: LocalizedStringResource("予定の詳細の見本", locale: locale))
            case .share:
                String(localized: LocalizedStringResource("シェアのカードの見本", locale: locale))
            }
        }

        /// 切り替えが文字で収まらないときに出す記号（SF Symbols）。
        var systemImage: String {
            switch self {
            case .home:
                "house"
            case .eventDetail:
                "calendar"
            case .share:
                "square.and.arrow.up"
            }
        }

        /// 暗幕とぼかし・飾りが見本に効くか。シェアのカードは背景の写真だけを地に使い、暗幕とぼかし・飾りは関わらない。
        var showsGroundStyle: Bool {
            self != .share
        }

        /// カードの見た目（`AppearanceCardStyle`）が見本に効くか。効くのはホームだけ。
        var showsCardStyle: Bool {
            self == .home
        }

        /// 見本に置くステッカーの画面。シェアのカードにはステッカーを載せないので nil。
        var stickerScreen: StickerScreen? {
            switch self {
            case .home:
                .home
            case .eventDetail:
                .eventDetail
            case .share:
                nil
            }
        }

        /// 並びのとなりの見本（`offset` が 1 なら次、-1 なら前）。端では動かない。
        func advanced(by offset: Int) -> Self {
            let all = Self.allCases
            guard let index = all.firstIndex(of: self) else {
                return self
            }
            return all[min(max(index + offset, 0), all.count - 1)]
        }
    }

    /// 見本のホームと予定の詳細を組む大きさ（pt）。iPhone の縦の画面（背景の写真の枠と同じ約 9:19.5）。これを縮めて見せる。
    static let canvasSize = CGSize(width: 390, height: (390 / PhotoCrop.backgroundAspectRatio).rounded())
    /// 見本のホームと予定の詳細の枠の角の丸み（pt。縮める前の大きさで数える）。見本を小さく見せても、端末の角のような形を保つ。
    static let canvasCornerRadius: CGFloat = 52
    /// 見本のホームと予定の詳細の上の、ステータスバーの分の余白（pt。縮める前の大きさで数える）。
    static let canvasTopInset: CGFloat = 54
    /// 見本に出す「これからの予定」の行の数。
    static let maxRows = 3

    /// 見本を幅 `width`（pt）で見せるときに縮める倍率。
    static func displayScaleFactor(width: CGFloat) -> CGFloat {
        max(width, 0) / canvasSize.width
    }

    /// 見本を高さ `height`（pt）で見せるときの大きさ（pt）。縦横の比は `canvasSize` のまま。
    /// 見せる大きさは画面の大きさで変わる（`AppearancePreviewLayout`）。
    static func displaySize(height: CGFloat) -> CGSize {
        let factor = max(height, 0) / canvasSize.height
        return CGSize(width: canvasSize.width * factor, height: canvasSize.height * factor)
    }

    /// 試着で描くもの。Plus が使えなくても、設定のとおりに描く。`oshiID` はどの推しの画面か（`backgroundOshiID(of:content:)`）、
    /// `screen` はステッカーを置く画面（nil なら置かない）。全画面の試着で長押ししている間（`isComparing`）は、着せ替える前（標準）の見た目にする。
    static func rendering(
        settings: AppearanceSettings,
        oshiID: Oshi.ID? = nil,
        screen: StickerScreen? = nil,
        isComparing: Bool = false
    ) -> AppearanceRendering {
        isComparing ? .standard : AppearanceRendering(settings: settings, isPlusUnlocked: true, oshiID: oshiID, screen: screen)
    }

    /// 見本 `kind` の推し（その推しの背景の写真があれば敷く）。実際の画面と同じく、ホームは絞り込んでいる推し（すべてのときは nil）、
    /// 予定の詳細とシェアのカードは、出す予定（`featuredItem(of:)`）の推し（推しなしの予定は nil）。
    static func backgroundOshiID(of kind: Kind, content: HomeContent) -> Oshi.ID? {
        switch kind {
        case .home:
            content.selectedOshiID
        case .eventDetail, .share:
            featuredItem(of: content)?.oshi?.id
        }
    }

    /// 見本 `kind` で描くもの。どの推しの画面かは `backgroundOshiID(of:content:)`。ホームと予定の詳細の見本には、その画面のステッカーを置く。
    static func rendering(
        settings: AppearanceSettings,
        kind: Kind,
        content: HomeContent,
        isComparing: Bool = false
    ) -> AppearanceRendering {
        rendering(
            settings: settings,
            oshiID: backgroundOshiID(of: kind, content: content),
            screen: kind.stickerScreen,
            isComparing: isComparing
        )
    }

    /// 見本に出すホームの中身。登録した予定から先頭の予定が決まればそれを、決まらない（予定が無い・終わった予定だけ）なら見本の推しと予定を出す。
    ///
    /// `selectedOshiID` は、着せ替えの画面の推しの帯で選んでいる推し（「すべて」なら nil）。登録した推しなら、ホームの見本をその推しで絞り込む。
    /// その推しに先頭の予定が無ければ、見本の先頭の予定（ピン留めのライブ）をその推しの予定として出す（その推しの背景の写真を、予定の詳細とシェアのカードの見本でも見せる）。
    static func content(
        events: [OshiEvent],
        oshis: [Oshi],
        selectedOshiID: Oshi.ID? = nil,
        today: CalendarDay,
        now: Date,
        locale: Locale = .app
    ) -> HomeContent {
        let selection = HomeContent.validSelection(selectedOshiID, among: oshis.map(\.id))
        let registered = HomeContent(
            events: events,
            oshis: oshis,
            selectedOshiID: selection,
            showsPastEvents: false,
            today: today,
            locale: locale
        )
        guard registered.featured == nil else {
            return registered
        }
        let sample = SampleData.make(today: today, now: now, locale: locale)
        if let selection, var event = sample.events.first {
            event.oshiID = selection
            return HomeContent(
                events: [event],
                oshis: oshis,
                selectedOshiID: selection,
                showsPastEvents: false,
                today: today,
                locale: locale
            )
        }
        return HomeContent(
            events: sample.events,
            oshis: sample.oshis,
            selectedOshiID: nil,
            showsPastEvents: false,
            today: today,
            locale: locale
        )
    }

    /// 見本に出す「これからの予定」の行。
    static func rows(of content: HomeContent) -> [HomeContent.Item] {
        Array(content.upcoming.prefix(maxRows))
    }

    /// 予定の詳細とシェアのカードの見本に出す予定。ホームの見本の先頭のカードと同じ予定（無ければ「これからの予定」の先頭）。
    static func featuredItem(of content: HomeContent) -> HomeContent.Item? {
        content.featured ?? content.upcoming.first
    }

    /// 調整画面で描く写真の短い辺（画素）。縦長の枠の上限（短い辺 `PhotoCropLayout.maximumFrameSide`）の長い辺を、拡大なしで引き伸ばさずに描ける大きさ。
    /// 横長の写真は枠の高さに合わせて写すので、正方形の枠（推しの写真）より大きく読む。
    static func cropDisplayShortSidePixels(displayScale: CGFloat) -> Int {
        let scale = displayScale.isFinite && displayScale > 0 ? displayScale : 1
        return Int((PhotoCropLayout.maximumFrameSide / PhotoCrop.backgroundAspectRatio * scale).rounded(.up))
    }

    /// 見本の読み上げの値。ホームと予定の詳細は、地に描いているものをすべて伝える
    /// （`背景の写真あり、暗幕の濃さ 50%、ぼかしの強さ 40%、推しの写真の飾りあり、飾りの形 丸、飾りの並べ方 ならべる、飾りの濃さ 40%、飾りの量 25%`）。
    /// ステッカーを置いているときは、その枚数も伝える（`…、ステッカー 3 枚`）。
    /// 推しごとの背景の写真を敷いているときは `推しの背景の写真あり` にする。
    /// シェアのカードは背景の写真だけを地に使うので、写真があるかだけを伝える（`背景の写真あり`）。
    /// ホームは、カードの見た目を既定（推し色・一覧のカードは透かさない）から変えているときだけ、その見た目も伝える
    /// （`…、カードの見た目 ガラス、透け具合 40%、一覧のカードも透かす`）。
    static func accessibilityValue(of rendering: AppearanceRendering, kind: Kind = .home, locale: Locale = .app) -> String {
        var parts: [String] = []
        if let photo = rendering.backgroundPhoto {
            parts.append(
                photo.isOshiBackground
                    ? String(localized: LocalizedStringResource("推しの背景の写真あり", locale: locale))
                    : String(localized: LocalizedStringResource("背景の写真あり", locale: locale))
            )
            if kind.showsGroundStyle {
                let scrim = percentText(photo.style.scrim, locale: locale)
                parts.append(String(localized: LocalizedStringResource("暗幕の濃さ \(scrim)", locale: locale)))
                let blur = percentText(photo.style.blur, locale: locale)
                parts.append(String(localized: LocalizedStringResource("ぼかしの強さ \(blur)", locale: locale)))
            }
        } else {
            parts.append(String(localized: LocalizedStringResource("背景の写真なし", locale: locale)))
        }
        guard kind.showsGroundStyle else {
            return EventText.joinedForSpeech(parts, locale: locale)
        }
        if let decoration = rendering.decoration {
            parts.append(String(localized: LocalizedStringResource("推しの写真の飾りあり", locale: locale)))
            let shape = decoration.shape.title(locale: locale)
            parts.append(String(localized: LocalizedStringResource("飾りの形 \(shape)", locale: locale)))
            let arrangement = decoration.arrangement.title(locale: locale)
            parts.append(String(localized: LocalizedStringResource("飾りの並べ方 \(arrangement)", locale: locale)))
            let opacity = percentText(decoration.opacity, locale: locale)
            parts.append(String(localized: LocalizedStringResource("飾りの濃さ \(opacity)", locale: locale)))
            let amount = percentText(decoration.amount, locale: locale)
            parts.append(String(localized: LocalizedStringResource("飾りの量 \(amount)", locale: locale)))
        } else {
            parts.append(String(localized: LocalizedStringResource("推しの写真の飾りなし", locale: locale)))
        }
        // ステッカーは置いているときだけ伝える（置いていない見本の読み上げは今までのまま）
        if !rendering.stickers.isEmpty {
            parts.append(String(localized: LocalizedStringResource("ステッカー \(rendering.stickers.count) 枚", locale: locale)))
        }
        if kind.showsCardStyle {
            parts += cardStyleParts(of: rendering.card, locale: locale)
        }
        return EventText.joinedForSpeech(parts, locale: locale)
    }

    /// ホームの見本の読み上げに足す、カードの見た目。既定（推し色・一覧のカードは透かさない）なら何も足さない。
    private static func cardStyleParts(of card: AppearanceCardStyle, locale: Locale) -> [String] {
        guard card != .default else {
            return []
        }
        let look = card.look.title(locale: locale)
        var parts = [String(localized: LocalizedStringResource("カードの見た目 \(look)", locale: locale))]
        if card.usesTransparency {
            let transparency = percentText(card.transparency, locale: locale)
            parts.append(String(localized: LocalizedStringResource("透け具合 \(transparency)", locale: locale)))
        }
        if card.isListTranslucent {
            parts.append(String(localized: LocalizedStringResource("一覧のカードも透かす", locale: locale)))
        }
        return parts
    }

    /// 全画面の試着の見本の読み上げの値。長押ししている間（`isComparing`）は `着せ替える前`、それ以外は見本に映しているもの。
    /// どの背景の写真を映しているかは、見本の中身 `content` の推しで決める（`rendering(settings:kind:content:isComparing:)`）。
    static func tryOnAccessibilityValue(
        of settings: AppearanceSettings,
        kind: Kind,
        content: HomeContent,
        isComparing: Bool,
        locale: Locale = .app
    ) -> String {
        guard !isComparing else {
            return String(localized: LocalizedStringResource("着せ替える前", locale: locale))
        }
        return accessibilityValue(of: rendering(settings: settings, kind: kind, content: content), kind: kind, locale: locale)
    }

    /// 暗幕の濃さ・ぼかしの強さ・飾りの濃さ・量（0〜1）を百分率の文字にする（`40%`）。スライダーの読み上げの値と、見本の読み上げの値に使う。
    static func percentText(_ value: Double, locale: Locale = .app) -> String {
        value.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }
}

//
//  AppearanceEditorTab.swift
//  OshiCon
//

import SwiftUI

/// 着せ替えの画面の設定のタブ。並びは「背景・ステッカー・飾り・カード・アイコン」（`allCases` の順）。
///
/// タブを足すときは、ここに case を足し、`AppearanceEditorTray` の `content(of:)` にそのタブの中身を足す。
/// タブごとの決まり（推しごとか全員共通か・効く画面・見本の中で点線で囲む所・使っているか）も、ここに足す。
nonisolated enum AppearanceEditorTab: String, CaseIterable, Identifiable, Sendable {
    /// 背景の写真（ON/OFF・写真を選ぶ／変える・外す・暗幕・ぼかし）。写真は推しの帯で選んだ推しの分（「すべて」なら共通）。
    case background
    /// ステッカー（作ったステッカーの棚・置いた枚数・置き方を変える。`StickerShelfTab`）。置き方は推しの帯で選んだ推しの分（「すべて」なら共通）。
    /// 効く画面はホームと予定の詳細で、シェアのカードには載せない。
    case sticker
    /// 飾り（ON/OFF・形・並べ方・濃さ・量・出す推し）。全員共通。
    case decoration
    /// ホームのカードの見た目（推し色・ガラス・推しの写真・透け具合・一覧のカードも透かす）。全員共通。
    case card
    /// ホーム画面のアプリアイコンの色（推し色の 12 色）。全員共通。開いている間は、見本をアイコンの見本にする（`AppearanceIconPreview`）。
    case icon

    var id: Self {
        self
    }

    var title: LocalizedStringKey {
        switch self {
        case .background:
            "背景"
        case .sticker:
            "ステッカー"
        case .decoration:
            "飾り"
        case .card:
            "カード"
        case .icon:
            "アイコン"
        }
    }

    /// タブの記号（SF Symbols）。
    var systemImage: String {
        switch self {
        case .background:
            "photo"
        case .sticker:
            "star.circle"
        case .decoration:
            "sparkles"
        case .card:
            "ticket"
        case .icon:
            "heart.square"
        }
    }

    /// 推しの帯で選んだ推しの分を変えるか（推しごと）、全員に効くか（全員共通）。タブの下の札で書き分ける。
    var scope: AppearanceEditorScope {
        switch self {
        case .background, .sticker:
            .perOshi
        case .decoration, .card, .icon:
            .shared
        }
    }

    /// タブの下の札に出す「効く画面」。効かない画面も、見本で切り替えられる画面は効かないことを示すために並べる。
    var effects: [AppearanceEditorEffect] {
        switch self {
        case .background:
            [.init(.home), .init(.eventDetail), .init(.share)]
        case .sticker, .decoration:
            [.init(.home), .init(.eventDetail), .init(.share, isApplied: false)]
        case .card:
            [.init(.home), .init(.eventDetail, isApplied: false), .init(.share, isApplied: false)]
        case .icon:
            [.init(.homeScreen)]
        }
    }

    /// 見本 `kind` にこのタブの設定が映らないときの案内。映るなら nil。
    /// 「アイコン」のタブは見本をアイコンの見本に替えるので、案内を出さない。
    func notice(for kind: AppearancePreview.Kind) -> AppearanceUnsupportedNotice? {
        switch (self, kind) {
        case (.sticker, .share):
            .stickerOnShare
        case (.decoration, .share):
            .decorationOnShare
        case (.card, .eventDetail):
            .cardOnEventDetail
        case (.card, .share):
            .cardOnShare
        default:
            nil
        }
    }

    /// 見本の中で点線で囲む所（このタブが変える所）。アイコンは見本に映らないので nil。
    /// ステッカーは置いたステッカーの範囲（置いていなければ囲まない）。
    var highlightedRegion: AppearancePreviewRegion? {
        switch self {
        case .background, .decoration:
            .ground
        case .sticker:
            .stickers
        case .card:
            .featuredCard
        case .icon:
            nil
        }
    }

    /// このタブの着せ替えを使っているか（タブの右上の点）。`oshiID` は推しの帯で選んでいる推し（「すべて」なら nil）。
    /// Plus が使えるかによらず、設定で決める（試着でも点を付ける）。
    /// - 背景: 背景が ON で、その推しの画面に敷く写真がある（推しの写真が無ければ共通の写真）
    /// - ステッカー: その推しの画面（ホームか予定の詳細）に置くステッカーがある（推しの置き方が無ければ共通の置き方）
    /// - 飾り: 飾りが ON
    /// - カード: 先頭のカードを推し色から変えたか、一覧のカードを透かしている
    /// - アイコン: ピンク（今までのアイコン）から変えた
    func isInUse(settings: AppearanceSettings, oshiID: Oshi.ID?) -> Bool {
        switch self {
        case .background:
            AppearanceRendering(settings: settings, isPlusUnlocked: true, oshiID: oshiID).backgroundPhoto != nil
        case .sticker:
            StickerScreen.allCases.contains { !settings.stickers(on: $0, oshiID: oshiID).isEmpty }
        case .decoration:
            settings.isDecorationEnabled
        case .card:
            settings.cardStyle.look != .oshiColor || settings.cardStyle.isListTranslucent
        case .icon:
            settings.appIconColor != .defaultColor
        }
    }
}

/// タブの着せ替えが、推しの帯で選んだ推しの分か、全員共通か。
nonisolated enum AppearanceEditorScope: Sendable {
    /// 推しの帯で選んだ推しの分（「すべて」なら共通の分）。画面の推しの分があればそれ、無ければ共通の分を使う。
    case perOshi
    /// 推しの帯で推しを選んでいても、すべての推しの画面に効く。
    case shared
}

/// タブの下の札の画面。
nonisolated enum AppearanceEditorScreen: String, CaseIterable, Sendable {
    case home
    case eventDetail
    case share
    /// ホーム画面（アプリアイコン）。
    case homeScreen

    /// 札の記号（SF Symbols）。
    var systemImage: String {
        switch self {
        case .home:
            "house"
        case .eventDetail:
            "calendar"
        case .share:
            "square.and.arrow.up"
        case .homeScreen:
            "apps.iphone"
        }
    }

    /// 札の名前（`ホーム`・`予定の詳細`・`シェア`・`ホーム画面`）。見本の切り替えと同じ名前にする。
    func title(locale: Locale = .app) -> String {
        switch self {
        case .home:
            AppearancePreview.Kind.home.title(locale: locale)
        case .eventDetail:
            AppearancePreview.Kind.eventDetail.title(locale: locale)
        case .share:
            AppearancePreview.Kind.share.title(locale: locale)
        case .homeScreen:
            String(localized: LocalizedStringResource("ホーム画面", locale: locale))
        }
    }
}

/// タブの下の札の 1 つ。効く画面か、効かない画面か。
nonisolated struct AppearanceEditorEffect: Hashable, Sendable {
    let screen: AppearanceEditorScreen
    let isApplied: Bool

    init(_ screen: AppearanceEditorScreen, isApplied: Bool = true) {
        self.screen = screen
        self.isApplied = isApplied
    }
}

/// 見本にタブの設定が映らないときに、見本の上に出す案内。
nonisolated enum AppearanceUnsupportedNotice: Sendable {
    /// ステッカーは、シェアのカードに載せない。
    case stickerOnShare
    /// 飾りは、シェアのカードに映らない（シェアのカードの地は背景の写真だけ）。
    case decorationOnShare
    /// カードの見た目は、予定の詳細に映らない（ホームだけ）。
    case cardOnEventDetail
    /// カードの見た目は、シェアのカードに映らない（ホームだけ）。
    case cardOnShare
}

/// 見本の中で、タップで変えに行ける所。今のタブが変える所は、見本の中で点線で囲む（`AppearanceEditorTab.highlightedRegion`）。
///
/// 範囲は見本が `AppearancePreviewRegionKey` で知らせる（先頭のカードはホームの見本、置いたステッカーは地の層 `StickerGroundLayer`）。
nonisolated enum AppearancePreviewRegion: Hashable, Sendable {
    /// 地（背景の写真・飾り）。押すと「背景」のタブを開く。
    case ground
    /// ホームの先頭の予定のカード。押すと「カード」のタブを開く。
    case featuredCard
    /// 置いたステッカー（すべてを囲む範囲）。押すと「ステッカー」のタブにして、置く画面を開く（`AppearanceSettingsScreen.open(_:)`）。
    case stickers

    /// 見本の `point` を押したときの所。先頭のカード（`featuredCard`。見本の中の範囲、無ければ nil）の中ならカード、
    /// 置いたステッカーの範囲（`stickers`。無ければ nil）の中ならステッカー、それ以外は地。ステッカーはカードの後ろにあるので、カードを先に見る。
    static func region(at point: CGPoint, featuredCard: CGRect?, stickers: CGRect? = nil) -> Self {
        if let featuredCard, featuredCard.contains(point) {
            return .featuredCard
        }
        if let stickers, stickers.contains(point) {
            return .stickers
        }
        return .ground
    }

    /// 押したときに開くタブ。
    var editorTab: AppearanceEditorTab {
        switch self {
        case .ground:
            .background
        case .featuredCard:
            .card
        case .stickers:
            .sticker
        }
    }
}

nonisolated extension AppearanceSettings {
    /// 推しの帯の点（その推しだけの着せ替えがあるか）。`oshiID` が nil なら共通の分（「すべて」）。
    /// 背景の写真（共通の写真・その推しの写真）と、ステッカーの置き方（共通・その推しの分。ホームか予定の詳細のどちらか）を数える。
    func hasOwnAppearance(for oshiID: Oshi.ID?) -> Bool {
        let scope = StickerScope(oshiID: oshiID)
        let hasOwnStickers = StickerScreen.allCases.contains { screen in
            !stickerPlacements(for: StickerPlacementTarget(screen: screen, scope: scope)).isEmpty
        }
        return backgroundPhotoFileName(for: oshiID) != nil || hasOwnStickers
    }
}

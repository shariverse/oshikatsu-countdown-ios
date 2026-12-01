//
//  AppearanceSettings.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 推し活カウントダウン Plus の着せ替えの設定。アプリ全体で 1 つ。
///
/// アプリだけの UserDefaults（`AppStorageKey`。`PrivacyInfo.xcprivacy` の CA92.1）に置き、SwiftData のスキーマは変えない。
/// 背景の写真のファイルは推しの写真と同じ置き場所（`OshiPhotoLibrary`。App Group のコンテナ）に置く。
/// 背景の写真は、共通の 1 枚（`backgroundPhotoFileName`）と推しごとの写真（`oshiBackgroundPhotoFileNames`）を持つ。どれを敷くかは `AppearanceRendering`。
/// ステッカーは、作ったものの棚（`stickerShelf`）と、画面 × 共通・推しごとの置き方（`stickerPlacements`）と、棚に入れた同梱のステッカー（`addedBundledStickerIDs`）を持つ。
/// 画像は `StickerLibrary`（App Group のコンテナ）。
/// Plus が使えなくなっても設定とファイルは残す（描くものは `AppearanceRendering` が決める）。
nonisolated struct AppearanceSettings: Equatable, Sendable {
    /// 背景の写真をホームと予定の詳細の地に敷く（写真を選んだときだけ効く）。既定は ON。
    var isBackgroundEnabled: Bool
    /// 地のハートと十字の代わりに、推しの丸い写真を並べる。既定は OFF。
    var isDecorationEnabled: Bool
    /// 背景の写真に掛ける暗幕の濃さとぼかしの強さ。背景が OFF でも残す。
    var backgroundStyle: AppearanceBackgroundStyle
    /// 背景の写真のファイル名（`OshiPhotoLibrary` の中の `<UUID>.jpg`）。選んでいなければ nil。
    var backgroundPhotoFileName: String?
    /// 飾りの形・並べ方・濃さ・量・出す推し。飾りが OFF でも残す。
    var decorationStyle: OshiPhotoDecorationStyle
    /// 推しごとの背景の写真のファイル名（推しの id → `OshiPhotoLibrary` の中の `<UUID>.jpg`）。写真を選んだ推しだけを入れる。
    /// その推しで絞り込んだホームと、その推しの予定の詳細・シェアのカードでは、共通の写真（`backgroundPhotoFileName`）の代わりに敷く。
    /// 推しを削除したら外す（`AppearanceStore.removeBackgroundPhoto(for:)`）。
    var oshiBackgroundPhotoFileNames: [Oshi.ID: String]
    /// ホーム画面のアプリアイコンの色（`AppIconRule`）。既定はピンク（今のアイコン）。Plus でなくても残す。
    var appIconColor: OshiColor
    /// ホームの先頭の予定のカードの見た目・透け具合・一覧のカードを透かすか。既定は推し色（今の見た目）。Plus でなくても残す。
    var cardStyle: AppearanceCardStyle
    /// 作ったステッカーの棚（新しいものが先。`StickerPlacementRules.maxShelfCount` 枚まで）。Plus でなくても作って残せる。
    private(set) var stickerShelf: [ShelfSticker]
    /// ステッカーの置き方（行き先 → 置いたステッカー。並びが重なり順）。置いていない行き先は入れない。
    /// 棚に無いステッカーは置かない。推しを削除したら、その推しの分を外す（`AppearanceStore.removeStickerPlacements(for:)`）。
    private(set) var stickerPlacements: [StickerPlacementTarget: [PlacedSticker]]
    /// 棚に入れた同梱のステッカー（`BundledSticker.id`）。棚から消しても残し、入れ直さない。
    private(set) var addedBundledStickerIDs: Set<String>

    init(
        isBackgroundEnabled: Bool = true,
        isDecorationEnabled: Bool = false,
        backgroundStyle: AppearanceBackgroundStyle = .default,
        backgroundPhotoFileName: String? = nil,
        decorationStyle: OshiPhotoDecorationStyle = .default,
        oshiBackgroundPhotoFileNames: [Oshi.ID: String] = [:],
        appIconColor: OshiColor = .defaultColor,
        cardStyle: AppearanceCardStyle = .default,
        stickerShelf: [ShelfSticker] = [],
        stickerPlacements: [StickerPlacementTarget: [PlacedSticker]] = [:],
        addedBundledStickerIDs: Set<String> = []
    ) {
        self.isBackgroundEnabled = isBackgroundEnabled
        self.isDecorationEnabled = isDecorationEnabled
        self.backgroundStyle = backgroundStyle
        self.backgroundPhotoFileName = backgroundPhotoFileName
        self.decorationStyle = decorationStyle
        self.oshiBackgroundPhotoFileNames = oshiBackgroundPhotoFileNames
        self.appIconColor = appIconColor
        self.cardStyle = cardStyle
        self.stickerShelf = Self.normalizedShelf(stickerShelf)
        self.stickerPlacements = [:]
        self.addedBundledStickerIDs = addedBundledStickerIDs
        for (target, stickers) in stickerPlacements {
            setStickerPlacements(stickers, for: target)
        }
    }

    /// UserDefaults から読む。書いていない項目は既定の値。写真の置き場所の外を指すファイル名は無いものとする。
    /// 暗幕・ぼかし・飾りの濃さ・量は範囲に収め、出さない推しの id は UUID として読めるものだけを使う。飾りの形・並べ方は、知らない値なら既定（丸・ならべる）。
    /// 暗幕とぼかしを書いていなければ、前の版の強さ（弱・中・強。`AppStorageKey.appearanceIntensity`）から読み替える。
    /// 推しごとの背景の写真は、推しの id が UUID として読め、ファイル名が写真の置き場所の中を指すものだけを使う。
    /// アプリアイコンの色は、知らない値ならピンク。カードの見た目は、知らない値なら推し色、透け具合は範囲に収める。
    /// ステッカーは読めるものだけを使う（`StickerSettingsCoding`）。
    init(defaults: UserDefaults) {
        let fileName = defaults.string(forKey: AppStorageKey.appearanceBackgroundPhoto)
        let legacyStyle = defaults.string(forKey: AppStorageKey.appearanceIntensity)
            .flatMap(AppearanceBackgroundStyle.init(legacyIntensity:)) ?? .default
        let scrim = defaults.object(forKey: AppStorageKey.appearanceBackgroundScrim) as? Double
        let blur = defaults.object(forKey: AppStorageKey.appearanceBackgroundBlur) as? Double
        let opacity = defaults.object(forKey: AppStorageKey.appearanceDecorationOpacity) as? Double
        let amount = defaults.object(forKey: AppStorageKey.appearanceDecorationAmount) as? Double
        let excluded = defaults.stringArray(forKey: AppStorageKey.appearanceDecorationExcludedOshis) ?? []
        let cardTransparency = defaults.object(forKey: AppStorageKey.appearanceCardTransparency) as? Double
        self.init(
            isBackgroundEnabled: defaults.object(forKey: AppStorageKey.appearanceBackgroundEnabled) as? Bool ?? true,
            isDecorationEnabled: defaults.object(forKey: AppStorageKey.appearanceDecorationEnabled) as? Bool ?? false,
            backgroundStyle: AppearanceBackgroundStyle(scrim: scrim ?? legacyStyle.scrim, blur: blur ?? legacyStyle.blur),
            backgroundPhotoFileName: fileName.flatMap { OshiPhotoLibrary.isValidFileName($0) ? $0 : nil },
            decorationStyle: OshiPhotoDecorationStyle(
                opacity: opacity ?? OshiPhotoDecorationStyle.defaultOpacity,
                amount: amount ?? OshiPhotoDecorationStyle.defaultAmount,
                excludedOshiIDs: Set(excluded.compactMap(UUID.init(uuidString:))),
                shape: defaults.string(forKey: AppStorageKey.appearanceDecorationShape)
                    .flatMap(OshiPhotoDecorationShape.init(rawValue:)) ?? .default,
                arrangement: defaults.string(forKey: AppStorageKey.appearanceDecorationArrangement)
                    .flatMap(OshiPhotoDecorationArrangement.init(rawValue:)) ?? .default
            ),
            oshiBackgroundPhotoFileNames: Self.oshiBackgroundPhotoFileNames(
                from: defaults.dictionary(forKey: AppStorageKey.appearanceOshiBackgroundPhotos) ?? [:]
            ),
            appIconColor: defaults.string(forKey: AppStorageKey.appearanceAppIcon).flatMap(OshiColor.init(rawValue:)) ?? .defaultColor,
            cardStyle: AppearanceCardStyle(
                look: defaults.string(forKey: AppStorageKey.appearanceCardLook).flatMap(AppearanceCardLook.init(rawValue:)) ?? .oshiColor,
                transparency: cardTransparency ?? AppearanceCardStyle.defaultTransparency,
                isListTranslucent: defaults.object(forKey: AppStorageKey.appearanceCardListTranslucent) as? Bool ?? false
            ),
            stickerShelf: StickerSettingsCoding.shelf(from: defaults.data(forKey: AppStorageKey.appearanceStickerShelf)),
            stickerPlacements: StickerSettingsCoding.placements(from: defaults.data(forKey: AppStorageKey.appearanceStickerPlacements)),
            addedBundledStickerIDs: Set(defaults.stringArray(forKey: AppStorageKey.appearanceBundledStickers) ?? [])
        )
    }

    /// UserDefaults の辞書（推しの id の文字列 → ファイル名）から、推しごとの背景の写真を読む。読めない項目は飛ばす。
    private static func oshiBackgroundPhotoFileNames(from stored: [String: Any]) -> [Oshi.ID: String] {
        stored.reduce(into: [:]) { result, entry in
            guard let oshiID = UUID(uuidString: entry.key),
                  let fileName = entry.value as? String,
                  OshiPhotoLibrary.isValidFileName(fileName) else {
                return
            }
            result[oshiID] = fileName
        }
    }

    /// 背景の写真のファイル名。`oshiID` が nil なら共通の写真、推しの id ならその推しの写真（共通の写真には戻らない）。選んでいなければ nil。
    func backgroundPhotoFileName(for oshiID: Oshi.ID?) -> String? {
        guard let oshiID else {
            return backgroundPhotoFileName
        }
        return oshiBackgroundPhotoFileNames[oshiID]
    }

    /// 背景の写真のファイル名を書き換える。`oshiID` が nil なら共通の写真、推しの id ならその推しの写真。nil を渡すと外す。
    mutating func setBackgroundPhotoFileName(_ fileName: String?, for oshiID: Oshi.ID?) {
        guard let oshiID else {
            backgroundPhotoFileName = fileName
            return
        }
        oshiBackgroundPhotoFileNames[oshiID] = fileName
    }

    /// UserDefaults に書く。写真が無ければファイル名のキーを消す（推しごとの写真が 1 つも無ければ、その辞書のキーも消す）。
    /// 出さない推しの id は並べて書く（同じ設定なら同じ値になる）。
    /// 暗幕とぼかしを書いたら、前の版の強さのキーは使わないので消す。
    func write(to defaults: UserDefaults) {
        defaults.set(isBackgroundEnabled, forKey: AppStorageKey.appearanceBackgroundEnabled)
        defaults.set(isDecorationEnabled, forKey: AppStorageKey.appearanceDecorationEnabled)
        defaults.set(backgroundStyle.scrim, forKey: AppStorageKey.appearanceBackgroundScrim)
        defaults.set(backgroundStyle.blur, forKey: AppStorageKey.appearanceBackgroundBlur)
        defaults.removeObject(forKey: AppStorageKey.appearanceIntensity)
        defaults.set(decorationStyle.opacity, forKey: AppStorageKey.appearanceDecorationOpacity)
        defaults.set(decorationStyle.amount, forKey: AppStorageKey.appearanceDecorationAmount)
        defaults.set(decorationStyle.excludedOshiIDs.map(\.uuidString).sorted(), forKey: AppStorageKey.appearanceDecorationExcludedOshis)
        defaults.set(decorationStyle.shape.rawValue, forKey: AppStorageKey.appearanceDecorationShape)
        defaults.set(decorationStyle.arrangement.rawValue, forKey: AppStorageKey.appearanceDecorationArrangement)
        defaults.set(appIconColor.rawValue, forKey: AppStorageKey.appearanceAppIcon)
        defaults.set(cardStyle.look.rawValue, forKey: AppStorageKey.appearanceCardLook)
        defaults.set(cardStyle.transparency, forKey: AppStorageKey.appearanceCardTransparency)
        defaults.set(cardStyle.isListTranslucent, forKey: AppStorageKey.appearanceCardListTranslucent)
        if let backgroundPhotoFileName {
            defaults.set(backgroundPhotoFileName, forKey: AppStorageKey.appearanceBackgroundPhoto)
        } else {
            defaults.removeObject(forKey: AppStorageKey.appearanceBackgroundPhoto)
        }
        if oshiBackgroundPhotoFileNames.isEmpty {
            defaults.removeObject(forKey: AppStorageKey.appearanceOshiBackgroundPhotos)
        } else {
            let stored = Dictionary(uniqueKeysWithValues: oshiBackgroundPhotoFileNames.map { ($0.key.uuidString, $0.value) })
            defaults.set(stored, forKey: AppStorageKey.appearanceOshiBackgroundPhotos)
        }
        writeStickers(to: defaults)
    }

    /// ステッカーの棚と置き方と、棚に入れた同梱のステッカーを書く。空ならキーを消す。
    private func writeStickers(to defaults: UserDefaults) {
        if let shelf = StickerSettingsCoding.data(shelf: stickerShelf) {
            defaults.set(shelf, forKey: AppStorageKey.appearanceStickerShelf)
        } else {
            defaults.removeObject(forKey: AppStorageKey.appearanceStickerShelf)
        }
        if let placements = StickerSettingsCoding.data(placements: stickerPlacements) {
            defaults.set(placements, forKey: AppStorageKey.appearanceStickerPlacements)
        } else {
            defaults.removeObject(forKey: AppStorageKey.appearanceStickerPlacements)
        }
        if addedBundledStickerIDs.isEmpty {
            defaults.removeObject(forKey: AppStorageKey.appearanceBundledStickers)
        } else {
            defaults.set(addedBundledStickerIDs.sorted(), forKey: AppStorageKey.appearanceBundledStickers)
        }
    }
}

// MARK: - ステッカー

nonisolated extension AppearanceSettings {
    /// 棚にもう足せないか（`StickerPlacementRules.maxShelfCount` 枚）。
    var isStickerShelfFull: Bool {
        stickerShelf.count >= StickerPlacementRules.maxShelfCount
    }

    /// 画面 `screen` の推し `oshiID` の画面に描くステッカー。その推しの置き方があればそれだけ、無ければ（`oshiID` が nil のときも）共通の置き方。
    func stickers(on screen: StickerScreen, oshiID: Oshi.ID?) -> [PlacedSticker] {
        if let oshiID, let own = stickerPlacements[StickerPlacementTarget(screen: screen, scope: .oshi(oshiID))], !own.isEmpty {
            return own
        }
        return stickerPlacements[StickerPlacementTarget(screen: screen, scope: .common)] ?? []
    }

    /// 行き先 `target` に置いたステッカー（共通の置き方には戻らない）。置いていなければ空。
    func stickerPlacements(for target: StickerPlacementTarget) -> [PlacedSticker] {
        stickerPlacements[target] ?? []
    }

    /// 棚のステッカー `fileName`。棚に無ければ nil。
    func shelfSticker(fileName: String) -> ShelfSticker? {
        stickerShelf.first { $0.fileName == fileName }
    }

    /// 棚の先頭にステッカーを足す。棚がいっぱい・同じファイルがある・ファイル名が置き場所の外を指すなら足さずに false。
    @discardableResult
    mutating func addShelfSticker(_ sticker: ShelfSticker) -> Bool {
        guard !isStickerShelfFull,
              StickerLibrary.isValidFileName(sticker.fileName),
              shelfSticker(fileName: sticker.fileName) == nil else {
            return false
        }
        stickerShelf.insert(sticker, at: 0)
        return true
    }

    /// 棚からステッカーを外し、置いたものもすべての行き先から外す。
    mutating func removeShelfSticker(fileName: String) {
        stickerShelf.removeAll { $0.fileName == fileName }
        for target in stickerPlacements.keys {
            setStickerPlacements(stickerPlacements(for: target).filter { $0.fileName != fileName }, for: target)
        }
    }

    /// 行き先 `target` の置き方を書き換える。棚に無いステッカーと同じ id の 2 枚目は外し、
    /// `StickerPlacementRules.maxStickersPerTarget` 枚までにする。空なら行き先ごと外す（推しの画面では共通の置き方に戻る）。
    mutating func setStickerPlacements(_ stickers: [PlacedSticker], for target: StickerPlacementTarget) {
        let shelfFileNames = Set(stickerShelf.map(\.fileName))
        var seen = Set<UUID>()
        let kept = stickers
            .filter { shelfFileNames.contains($0.fileName) && seen.insert($0.id).inserted }
            .prefix(StickerPlacementRules.maxStickersPerTarget)
        stickerPlacements[target] = kept.isEmpty ? nil : Array(kept)
    }

    /// 同梱のステッカー `id` を、棚に入れたことにする（棚がいっぱいで入れられなかったときも）。
    mutating func markBundledStickerAdded(_ id: String) {
        addedBundledStickerIDs.insert(id)
    }

    /// 推し `oshiID` の置き方を、すべての画面から外す（推しを削除したとき）。
    mutating func removeStickerPlacements(for oshiID: Oshi.ID) {
        for screen in StickerScreen.allCases {
            stickerPlacements[StickerPlacementTarget(screen: screen, scope: .oshi(oshiID))] = nil
        }
    }

    /// 棚を、置き場所の中を指すファイル名の、重ならないものだけ、上限の枚数までにする。
    private static func normalizedShelf(_ shelf: [ShelfSticker]) -> [ShelfSticker] {
        var seen = Set<String>()
        let kept = shelf.filter { StickerLibrary.isValidFileName($0.fileName) && seen.insert($0.fileName).inserted }
        return Array(kept.prefix(StickerPlacementRules.maxShelfCount))
    }
}

/// 背景の写真に掛ける暗幕の濃さとぼかしの強さ。着せ替えの画面の 2 つのスライダー（0〜1）で変える。
///
/// 幕の色はライトでは地の色（`palette.background`）、ダークでは黒。背景の推しが見えるよう、いちばん濃く・強くしても
/// 幕は 0.6（ライト・飾りなし）、ぼかしは 10pt までにする。
/// 幕では文字の読みやすさを守らない。背景の写真を敷いているときは、地の上に直接描く文字（見出し・案内）の後ろに
/// カードの地の色の板を敷き（`AppearanceTextPlate`）、写真の色や幕の濃さによらず 4.5:1 以上にする。
/// 飾り（推しの丸い写真）を重ねるときは、写真の上でも丸い写真が見分けられるよう幕を少し濃くする。
nonisolated struct AppearanceBackgroundStyle: Equatable, Sendable {
    /// 暗幕の濃さ（スライダーの位置）の範囲。0 は幕なし（ライト・飾りなし）、1 はいちばん濃い。
    static let scrimRange: ClosedRange<Double> = 0...1
    /// ぼかしの強さ（スライダーの位置）の範囲。0 はぼかさない、1 はいちばん強い。
    static let blurRange: ClosedRange<Double> = 0...1
    /// 暗幕の濃さの既定。前の版の「中」（幕 0.30）と同じ。
    static let defaultScrim = 0.5
    /// ぼかしの強さの既定。前の版の「中」（4pt）と同じ。
    static let defaultBlur = 0.4

    /// 暗幕の濃さをいちばん濃くしたときの、ライトで飾りを重ねないときの幕の不透明度。前の版の「強」（0.45）が位置 0.75 になる。
    static let maxPlainScrimOpacity = 0.6
    /// ダークの外観で幕に足す不透明度。地を暗く保つため、ライトより濃くする。
    static let darkScrimOffset = 0.1
    /// 飾り（推しの丸い写真）を重ねるときに幕に足す不透明度。写真の上でも丸い写真が見分けられるようにする。
    static let decoratedScrimOffset = 0.2
    /// ぼかしの強さをいちばん強くしたときの半径（pt）。前の版の「強」と同じ。
    static let maxBlurRadius: CGFloat = 10

    static let `default` = Self()

    /// 縦長の写真の左右の余り（iPad・横向き）を埋める、同じ写真のぼかしの半径（pt）。暗幕とぼかしの設定によらず同じ。
    static let sideFillBlurRadius: CGFloat = 60

    /// ホームの地の上の端に掛ける、幕の色のグラデーションの高さ（pt。ステータスバーより少し下まで）。
    /// 幕は薄くでき、飾り（推しの丸い写真）は濃くできるので、写真の色によってはステータスバーの文字（時刻・電池）が読めなくなる。上の端だけ幕の色で覆う。
    static let statusBarFadeHeight: CGFloat = 110

    /// 上の端のグラデーションの、いちばん上の不透明度。写真が真っ白・真っ黒でもステータスバーの文字（ライトは黒、ダークは白）が 4.5:1 以上になる濃さ。
    static let statusBarFadeOpacity = 0.85

    /// 暗幕の濃さ（スライダーの位置）。範囲の外の値は範囲に収める。
    var scrim: Double {
        didSet {
            scrim = Self.clamped(scrim, to: Self.scrimRange, fallback: Self.defaultScrim)
        }
    }

    /// ぼかしの強さ（スライダーの位置）。範囲の外の値は範囲に収める。
    var blur: Double {
        didSet {
            blur = Self.clamped(blur, to: Self.blurRange, fallback: Self.defaultBlur)
        }
    }

    init(scrim: Double = defaultScrim, blur: Double = defaultBlur) {
        self.scrim = Self.clamped(scrim, to: Self.scrimRange, fallback: Self.defaultScrim)
        self.blur = Self.clamped(blur, to: Self.blurRange, fallback: Self.defaultBlur)
    }

    /// 前の版（TestFlight）で保存した強さ（`weak`・`medium`・`strong`）を、同じ見た目になるスライダーの位置にする。知らない値なら nil。
    init?(legacyIntensity: String) {
        switch legacyIntensity {
        case "weak":
            self.init(scrim: 0.25, blur: 0)
        case "medium":
            self.init(scrim: 0.5, blur: 0.4)
        case "strong":
            self.init(scrim: 0.75, blur: 1)
        default:
            return nil
        }
    }

    /// 写真に掛ける幕の不透明度（0〜1）。`isDecorated` は、写真の上に飾り（推しの丸い写真）を重ねるか。
    /// ライトで飾りを重ねないときは 0〜0.6 で、ダークは 0.1、飾りを重ねるときは 0.2 濃くする（いちばん濃くて 0.9）。
    func scrimOpacity(isDark: Bool, isDecorated: Bool) -> Double {
        Self.maxPlainScrimOpacity * scrim
            + (isDark ? Self.darkScrimOffset : 0)
            + (isDecorated ? Self.decoratedScrimOffset : 0)
    }

    /// 写真に掛けるぼかしの半径（pt）。0 ならぼかさない。
    var blurRadius: CGFloat {
        Self.maxBlurRadius * CGFloat(blur)
    }

    /// 写真に掛ける幕の色。ライトでは地の色、ダークでは黒。
    static func scrimColor(in theme: AppTheme) -> AdaptiveColor {
        AdaptiveColor(light: theme.palette.background.light, dark: .black)
    }

    /// 色 `photo` の写真に幕を掛けた後の地の色（ぼかしは色を変えないので数えない）。コントラストを確かめるのに使う。
    func ground(over photo: RGBColor, in theme: AppTheme, isDark: Bool, isDecorated: Bool) -> RGBColor {
        photo.mixed(
            with: Self.scrimColor(in: theme).resolved(isDark: isDark),
            fraction: scrimOpacity(isDark: isDark, isDecorated: isDecorated)
        )
    }

    private static func clamped(_ value: Double, to range: ClosedRange<Double>, fallback: Double) -> Double {
        value.isNaN ? fallback : min(max(value, range.lowerBound), range.upperBound)
    }
}

/// 着せ替えで実際に描くもの。Plus が使えるかと設定（`AppearanceSettings`）と、どの推しの画面か（`oshiID`）・どの画面か（`screen`）から決める。
///
/// Plus が使えないときは標準（背景の写真も推しの写真の飾りもステッカーも無し、カードは推し色）にする。設定とファイルはそのまま残す（また使えるようになったら戻る）。
/// 背景の写真は、その推しの写真があればそれ、無ければ（推しを決めていない画面も）共通の写真。どちらも無ければ敷かない。
/// ステッカーも同じく、その画面のその推しの置き方があればそれだけ、無ければ共通の置き方（`AppearanceSettings.stickers(on:oshiID:)`）。
/// 推しは、ホームでは絞り込んでいる推し（すべてのときは nil）、予定の詳細とシェアのカードではその予定の推し（推しなしの予定は nil）。
nonisolated struct AppearanceRendering: Equatable, Sendable {
    /// 地に敷く背景の写真。
    nonisolated struct BackgroundPhoto: Equatable, Sendable {
        let fileName: String
        let style: AppearanceBackgroundStyle
        /// 推しごとの写真のときは、その推しの id。共通の写真は nil。
        let oshiID: Oshi.ID?

        init(fileName: String, style: AppearanceBackgroundStyle, oshiID: Oshi.ID? = nil) {
            self.fileName = fileName
            self.style = style
            self.oshiID = oshiID
        }

        /// 推しごとの写真か（共通の写真でないか）。
        var isOshiBackground: Bool {
            oshiID != nil
        }
    }

    /// 地に敷く背景の写真。敷かないときは nil。
    let backgroundPhoto: BackgroundPhoto?
    /// 地に並べる推しの写真の飾りの形・並べ方・濃さ・量・出す推し。飾りを描かないときは nil。
    let decoration: OshiPhotoDecorationStyle?
    /// ホームのカードの見た目（先頭の予定のカード・一覧のカード）。ホーム（と見本・全画面の試着のホーム）だけが使う。
    /// 透かすものが無ければ透け具合は既定にそろえる（`AppearanceCardStyle.rendered`）。
    let card: AppearanceCardStyle
    /// 地に置くステッカー（並びが重なり順）。置かないときは空。シェアのカードには載せない。
    let stickers: [PlacedSticker]

    /// 標準の見た目（着せ替えなし）。
    static let standard = Self(backgroundPhoto: nil, decoration: nil)

    init(
        backgroundPhoto: BackgroundPhoto?,
        decoration: OshiPhotoDecorationStyle?,
        card: AppearanceCardStyle = .default,
        stickers: [PlacedSticker] = []
    ) {
        self.backgroundPhoto = backgroundPhoto
        self.decoration = decoration
        self.card = card.rendered
        self.stickers = stickers
    }

    /// 地のハートと十字の代わりに、推しの丸い写真の飾りを描くか。
    var showsOshiPhotoDecoration: Bool {
        decoration != nil
    }

    /// Plus が使えるかと設定から決める。背景の写真は、Plus が使え、背景を ON にしていて、写真を選んでいるときだけ敷く。
    /// `oshiID` はどの推しの画面か（ホームは絞り込んでいる推し、予定の詳細とシェアのカードはその予定の推し）。
    /// その推しの写真があればそれを、無ければ（`oshiID` が nil のときも）共通の写真を敷く。
    /// `screen` はステッカーを置く画面（ホーム・予定の詳細）。nil（シェアのカードなど）ならステッカーを置かない。
    init(settings: AppearanceSettings, isPlusUnlocked: Bool, oshiID: Oshi.ID? = nil, screen: StickerScreen? = nil) {
        guard isPlusUnlocked else {
            self = .standard
            return
        }
        backgroundPhoto = settings.isBackgroundEnabled ? Self.backgroundPhoto(settings: settings, oshiID: oshiID) : nil
        // 飾りが OFF のときは形・並べ方・濃さ・量を持たない（設定に残っていても標準の見た目と同じにする）
        decoration = settings.isDecorationEnabled ? settings.decorationStyle : nil
        card = settings.cardStyle.rendered
        stickers = screen.map { settings.stickers(on: $0, oshiID: oshiID) } ?? []
    }

    /// 推し `oshiID` の画面に敷く背景の写真。その推しの写真があればそれ、無ければ共通の写真。どちらも無ければ nil。
    /// 写真の置き場所の外を指すファイル名は無いものとする。
    private static func backgroundPhoto(settings: AppearanceSettings, oshiID: Oshi.ID?) -> BackgroundPhoto? {
        if let oshiID,
           let fileName = settings.oshiBackgroundPhotoFileNames[oshiID],
           OshiPhotoLibrary.isValidFileName(fileName) {
            return BackgroundPhoto(fileName: fileName, style: settings.backgroundStyle, oshiID: oshiID)
        }
        guard let fileName = settings.backgroundPhotoFileName, OshiPhotoLibrary.isValidFileName(fileName) else {
            return nil
        }
        return BackgroundPhoto(fileName: fileName, style: settings.backgroundStyle)
    }

    /// 標準の見た目か。
    var isStandard: Bool {
        self == .standard
    }

    /// 地に写真（背景の写真か、推しの丸い写真の飾りか、ステッカー）を描くか。
    ///
    /// 描くときは、写真の色や濃さによらず読めるよう、ホームの地の上に直接描く文字の後ろに板を敷き（`AppearanceTextPlate`）、
    /// ホームの上の端をステータスバーのために幕の色で覆う（`AppearanceStatusBarFade`）。
    /// 飾りだけで写真のある推しがいない（テーマの模様のまま）ときも、同じにする（出す推しが変わるたびに見出しが変わらないように）。
    /// カードの見た目は地に描かないので数えない。
    var drawsPhotosOnGround: Bool {
        backgroundPhoto != nil || decoration != nil || !stickers.isEmpty
    }
}

//
//  AppearanceStore.swift
//  OshiCon
//

import Foundation
import Observation

/// 推し活カウントダウン Plus の着せ替えの設定（`AppearanceSettings`）と、背景の写真のファイルを持つ。
///
/// - 設定はアプリだけの UserDefaults に、背景の写真は `photos`（推しの写真と同じ置き場所）に置く
/// - 背景の写真は、共通の 1 枚と推しごとの写真を持つ（`oshiID` が nil なら共通）。差し替える・外すときは、前のファイルを消す
/// - 推しを削除したら、その推しの背景の写真も外して消す（`OshiEditing.delete(oshiID:)` が呼ぶ）
/// - Plus が使えるかにかかわらず保存する（Plus でない人も試着で選んだ写真を残し、買ったらそのまま使う）。描くものは `rendering(isPlusUnlocked:)`
///
/// - 書き出したステッカーは `stickers`（App Group のコンテナの Stickers）に置き、棚と置き方を設定に持つ。棚から消したら置いたものも外し、
///   推しを削除したら、その推しの置き方も外す（`OshiEditing.delete(oshiID:)` が呼ぶ）。Plus でなくても作って置いて残せる
/// - 同梱のステッカー（`BundledSticker`）は、起動したときに、まだ入れていないものを棚に入れる（`addBundledStickers(_:bundle:)`）
///
/// UI テスト・スクリーンショット（メモリ上のストア）では端末の設定を書き換えないよう、別の UserDefaults と一時ディレクトリを使い、
/// 起動するたびに空にする（`forLaunch()`。ステッカーは背景の写真の一時ディレクトリの中の Stickers）。
@Observable
final class AppearanceStore {
    /// メモリ上のストアのときに使う UserDefaults の名前。
    static let inMemorySuiteName = "jp.shilokuma.OshiCon.InMemoryAppearance"

    /// メモリ上のストアのときに、背景の写真を置く一時ディレクトリ。
    static var inMemoryPhotosDirectory: URL {
        FileManager.default.temporaryDirectory.appending(path: "InMemoryAppearancePhotos", directoryHint: .isDirectory)
    }

    private(set) var settings: AppearanceSettings

    /// 背景の写真の置き場所。背景の写真を読むときもここから読む。
    @ObservationIgnored let photos: OshiPhotoLibrary
    /// 書き出したステッカーの置き場所。
    @ObservationIgnored let stickers: StickerLibrary
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, photos: OshiPhotoLibrary = .shared, stickers: StickerLibrary = .shared) {
        self.defaults = defaults
        self.photos = photos
        self.stickers = stickers
        settings = AppearanceSettings(defaults: defaults)
    }

    /// 起動するときの着せ替えの設定。メモリ上のストアのときは、端末の設定と写真の置き場所に触れず、空から始める。
    static func forLaunch(usesInMemoryStore: Bool = LaunchOptions.usesInMemoryStore) -> AppearanceStore {
        guard usesInMemoryStore else {
            return AppearanceStore()
        }
        return volatile(suiteName: inMemorySuiteName, directory: inMemoryPhotosDirectory)
    }

    /// `suiteName` の UserDefaults と `directory` を空にしてから使う。ステッカーは `directory` の中の Stickers に置く（一緒に空になる）。
    static func volatile(suiteName: String, directory: URL) -> AppearanceStore {
        let defaults = UserDefaults(suiteName: suiteName) ?? UserDefaults()
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
        return AppearanceStore(
            defaults: defaults,
            photos: OshiPhotoLibrary(directory: directory),
            stickers: StickerLibrary(directory: directory.appending(path: "Stickers", directoryHint: .isDirectory))
        )
    }

    /// Plus が使えるかと設定から、実際に描くもの。`oshiID` はどの推しの画面か（その推しの背景の写真があれば敷く。`AppearanceRendering`）。
    /// `screen` はステッカーを置く画面（nil ならステッカーを置かない）。
    func rendering(isPlusUnlocked: Bool, oshiID: Oshi.ID? = nil, screen: StickerScreen? = nil) -> AppearanceRendering {
        AppearanceRendering(settings: settings, isPlusUnlocked: isPlusUnlocked, oshiID: oshiID, screen: screen)
    }

    /// 背景の写真を地に敷くか。
    var isBackgroundEnabled: Bool {
        get { settings.isBackgroundEnabled }
        set { update { $0.isBackgroundEnabled = newValue } }
    }

    /// 地の飾りを推しの丸い写真にするか。
    var isDecorationEnabled: Bool {
        get { settings.isDecorationEnabled }
        set { update { $0.isDecorationEnabled = newValue } }
    }

    /// 飾りの濃さ（丸い写真の不透明度）。範囲の外の値は範囲に収める。
    var decorationOpacity: Double {
        get { settings.decorationStyle.opacity }
        set { update { $0.decorationStyle.opacity = newValue } }
    }

    /// 飾りの量（0 は少なめ、1 は埋め尽くす）。範囲の外の値は範囲に収める。
    var decorationAmount: Double {
        get { settings.decorationStyle.amount }
        set { update { $0.decorationStyle.amount = newValue } }
    }

    /// 飾りの形（丸・ハート・星・缶バッジ・チェキ）。
    var decorationShape: OshiPhotoDecorationShape {
        get { settings.decorationStyle.shape }
        set { update { $0.decorationStyle.shape = newValue } }
    }

    /// 飾りの並べ方（ならべる・ちらす）。
    var decorationArrangement: OshiPhotoDecorationArrangement {
        get { settings.decorationStyle.arrangement }
        set { update { $0.decorationStyle.arrangement = newValue } }
    }

    /// 推し `oshiID` を飾りに出すかを切り替える。あわせて、もういない推し（`existingOshiIDs` に無い推し）の分を設定から外す。
    func setDecorationIncludes(_ oshiID: UUID, _ isIncluded: Bool, existingOshiIDs: Set<UUID>) {
        update { settings in
            var excluded = settings.decorationStyle.excludedOshiIDs.intersection(existingOshiIDs)
            if isIncluded {
                excluded.remove(oshiID)
            } else {
                excluded.insert(oshiID)
            }
            settings.decorationStyle.excludedOshiIDs = excluded
        }
    }

    /// ホーム画面のアプリアイコンの色。Plus でなくても選んで残せる（ホーム画面に出すかは `AppIconRule`）。
    var appIconColor: OshiColor {
        get { settings.appIconColor }
        set { update { $0.appIconColor = newValue } }
    }

    /// ホームの先頭の予定のカードの見た目。Plus でなくても選んで残せる（ホームに効くかは `AppearanceRendering`）。
    var cardLook: AppearanceCardLook {
        get { settings.cardStyle.look }
        set { update { $0.cardStyle.look = newValue } }
    }

    /// ガラスのカードと透かした一覧のカードの透け具合（スライダーの位置）。範囲の外の値は範囲に収める。
    var cardTransparency: Double {
        get { settings.cardStyle.transparency }
        set { update { $0.cardStyle.transparency = newValue } }
    }

    /// ホームの予定の一覧のカードも透かすか。
    var isCardListTranslucent: Bool {
        get { settings.cardStyle.isListTranslucent }
        set { update { $0.cardStyle.isListTranslucent = newValue } }
    }

    /// 背景の写真に掛ける暗幕の濃さ（スライダーの位置）。範囲の外の値は範囲に収める。
    var backgroundScrim: Double {
        get { settings.backgroundStyle.scrim }
        set { update { $0.backgroundStyle.scrim = newValue } }
    }

    /// 背景の写真に掛けるぼかしの強さ（スライダーの位置）。範囲の外の値は範囲に収める。
    var backgroundBlur: Double {
        get { settings.backgroundStyle.blur }
        set { update { $0.backgroundStyle.blur = newValue } }
    }

    /// 背景の写真を、調整した範囲 `crop`（縦長の枠。`PhotoCrop.backgroundAspectRatio`）で切り抜いて取り込み、差し替える。
    /// `oshiID` が nil なら共通の写真、推しの id ならその推しの写真を差し替える。
    /// 差し替えたら前の写真を消す（ほかの推しの写真と共通の写真は残す）。読めない写真なら何も変えずに false。
    @discardableResult
    func replaceBackgroundPhoto(_ data: Data, crop: PhotoCrop, for oshiID: Oshi.ID? = nil) async throws -> Bool {
        guard let fileName = try await photos.importPhoto(data, crop: crop, maxPixelLength: PhotoResizer.maxBackgroundPixelLength) else {
            return false
        }
        // 取り込みの間に別の写真に差し替わっていても、そのとき持っている写真を消す（使わないファイルを残さない）
        let previous = settings.backgroundPhotoFileName(for: oshiID)
        update { $0.setBackgroundPhotoFileName(fileName, for: oshiID) }
        if let previous, previous != fileName {
            photos.delete(fileName: previous)
        }
        return true
    }

    /// 背景の写真を外し、ファイルを消す。`oshiID` が nil なら共通の写真、推しの id ならその推しの写真。ほかの設定と写真はそのまま。
    /// 推しを削除したときも呼ぶ（その推しの写真と設定を残さない）。
    func removeBackgroundPhoto(for oshiID: Oshi.ID? = nil) {
        guard let previous = settings.backgroundPhotoFileName(for: oshiID) else {
            return
        }
        update { $0.setBackgroundPhotoFileName(nil, for: oshiID) }
        photos.delete(fileName: previous)
    }

    // MARK: - ステッカー

    /// 作ったステッカーの棚（新しいものが先）。
    var stickerShelf: [ShelfSticker] {
        settings.stickerShelf
    }

    /// 書き出したステッカーの PNG `pngData` を保存し、棚の先頭に足す。`hasOutline`・`hasShadow` は置くときの既定。
    /// 棚がいっぱい（`StickerPlacementRules.maxShelfCount` 枚）なら保存せずに nil。保存に失敗したら投げる。
    func addSticker(pngData: Data, hasOutline: Bool, hasShadow: Bool) async throws -> ShelfSticker? {
        guard !settings.isStickerShelfFull else {
            return nil
        }
        let fileName = try await stickers.save(pngData: pngData)
        let sticker = ShelfSticker(fileName: fileName, hasOutline: hasOutline, hasShadow: hasShadow)
        var isAdded = false
        update { isAdded = $0.addShelfSticker(sticker) }
        // 保存している間に棚がいっぱいになっていたら、使わないファイルを残さない
        guard isAdded else {
            stickers.delete(fileName: fileName)
            return nil
        }
        return sticker
    }

    /// 同梱のステッカー（`BundledSticker`）のうち、まだ棚に入れていないものを入れる（起動のたびに呼ぶ。`OshiCon` の init）。
    /// - 白いふちと影は ON で入れ、`stickers` の順に棚に並ぶよう、後ろから先頭に足す
    /// - 入れたものは覚え（`AppearanceSettings.addedBundledStickerIDs`）、棚から消しても入れ直さない。あとの版で絵を足したら、その絵だけを入れる
    /// - 棚がいっぱいで入れられなかったものも、入れたことにする（棚が空いたときに、急に増えないように）
    /// - 同梱の PNG が読めないものは飛ばし、保存に失敗したらそこでやめる（どちらも入れたことにせず、次の起動でもう一度入れる）
    func addBundledStickers(_ stickers: [BundledSticker] = BundledSticker.all, bundle: Bundle = .main) async {
        for sticker in stickers.reversed() where !settings.addedBundledStickerIDs.contains(sticker.id) {
            guard let pngData = await sticker.shelfPNGData(in: bundle),
                  // 作っている間に、ほかの呼び出しが入れていたら入れない
                  !settings.addedBundledStickerIDs.contains(sticker.id) else {
                continue
            }
            do {
                _ = try await addSticker(pngData: pngData, hasOutline: true, hasShadow: true)
            } catch {
                return
            }
            update { $0.markBundledStickerAdded(sticker.id) }
        }
    }

    /// 棚からステッカーを消す。置いたものもすべての画面から外し、ファイルを消す。棚に無ければ何もしない。
    func deleteSticker(fileName: String) {
        guard settings.shelfSticker(fileName: fileName) != nil else {
            return
        }
        update { $0.removeShelfSticker(fileName: fileName) }
        stickers.delete(fileName: fileName)
    }

    /// 行き先 `target` に置いたステッカー（推しの行き先でも共通の置き方には戻らない）。
    func stickerPlacements(for target: StickerPlacementTarget) -> [PlacedSticker] {
        settings.stickerPlacements(for: target)
    }

    /// 行き先 `target` の置き方を書き換える。棚に無いステッカーは外し、上限の枚数までにする（`AppearanceSettings.setStickerPlacements(_:for:)`）。
    func setStickerPlacements(_ placements: [PlacedSticker], for target: StickerPlacementTarget) {
        update { $0.setStickerPlacements(placements, for: target) }
    }

    /// 推し `oshiID` のステッカーの置き方を、すべての画面から外す（推しを削除したとき）。棚のステッカーは残す。
    func removeStickerPlacements(for oshiID: Oshi.ID) {
        update { $0.removeStickerPlacements(for: oshiID) }
    }

    private func update(_ change: (inout AppearanceSettings) -> Void) {
        var changed = settings
        change(&changed)
        guard changed != settings else {
            return
        }
        settings = changed
        changed.write(to: defaults)
    }
}

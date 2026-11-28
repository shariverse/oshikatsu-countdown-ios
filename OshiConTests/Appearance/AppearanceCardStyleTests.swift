//
//  AppearanceCardStyleTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

struct AppearanceCardStyleTests {
    @Test("書いたことが無ければ、カードは推し色・透け具合 40%・一覧のカードは透かさない")
    func defaults() throws {
        let settings = AppearanceSettings(defaults: try AppearanceFixtures.makeDefaults())
        #expect(settings.cardStyle == .default)
        #expect(settings.cardStyle.look == .oshiColor)
        #expect(settings.cardStyle.transparency == 0.4)
        #expect(!settings.cardStyle.isListTranslucent)
    }

    @Test("書いたカードの見た目・透け具合・一覧のカードを読める", arguments: AppearanceCardLook.allCases, [false, true])
    func readWrite(look: AppearanceCardLook, isListTranslucent: Bool) throws {
        let defaults = try AppearanceFixtures.makeDefaults()
        let settings = AppearanceSettings(
            cardStyle: AppearanceCardStyle(look: look, transparency: 0.85, isListTranslucent: isListTranslucent)
        )
        settings.write(to: defaults)
        #expect(AppearanceSettings(defaults: defaults) == settings)
        #expect(defaults.string(forKey: AppStorageKey.appearanceCardLook) == look.rawValue)
    }

    @Test("知らない見た目は推し色、範囲の外の透け具合は範囲に収め、数でない値は既定にする")
    func invalidValues() throws {
        let defaults = try AppearanceFixtures.makeDefaults()
        defaults.set("hologram", forKey: AppStorageKey.appearanceCardLook)
        defaults.set(3.0, forKey: AppStorageKey.appearanceCardTransparency)
        defaults.set("yes", forKey: AppStorageKey.appearanceCardListTranslucent)
        let settings = AppearanceSettings(defaults: defaults)
        #expect(settings.cardStyle.look == .oshiColor)
        #expect(settings.cardStyle.transparency == 1)
        #expect(!settings.cardStyle.isListTranslucent)

        defaults.set(-1.0, forKey: AppStorageKey.appearanceCardTransparency)
        #expect(AppearanceSettings(defaults: defaults).cardStyle.transparency == 0)
        #expect(AppearanceCardStyle(transparency: .nan).transparency == AppearanceCardStyle.defaultTransparency)
        var style = AppearanceCardStyle()
        style.transparency = 2
        #expect(style.transparency == 1)
        style.transparency = .nan
        #expect(style.transparency == AppearanceCardStyle.defaultTransparency)
    }

    @Test("透け具合が効くのは、ガラスのカードか一覧のカードを透かすときだけ")
    func usesTransparency() {
        #expect(!AppearanceCardStyle(look: .oshiColor).usesTransparency)
        #expect(!AppearanceCardStyle(look: .oshiPhoto).usesTransparency)
        #expect(AppearanceCardStyle(look: .glass).usesTransparency)
        #expect(AppearanceCardStyle(look: .oshiColor, isListTranslucent: true).usesTransparency)
        #expect(AppearanceCardStyle(look: .oshiPhoto, isListTranslucent: true).usesTransparency)
    }

    @Test("描くときは、透かすものが無ければ透け具合を既定にそろえる（推し色なら標準と同じ）")
    func rendered() {
        #expect(AppearanceCardStyle(look: .oshiColor, transparency: 0.9).rendered == .default)
        #expect(AppearanceCardStyle(look: .oshiPhoto, transparency: 0.9).rendered == AppearanceCardStyle(look: .oshiPhoto))
        let glass = AppearanceCardStyle(look: .glass, transparency: 0.9)
        #expect(glass.rendered == glass)
        let list = AppearanceCardStyle(look: .oshiColor, transparency: 0.2, isListTranslucent: true)
        #expect(list.rendered == list)
    }

    @Test("Plus でなければ、カードの見た目を選んでいても推し色のまま（設定は残す）")
    func lockedIsStandard() {
        let card = AppearanceCardStyle(look: .glass, transparency: 0.7, isListTranslucent: true)
        let settings = AppearanceSettings(cardStyle: card)
        let rendering = AppearanceRendering(settings: settings, isPlusUnlocked: false)
        #expect(rendering.card == .default)
        #expect(rendering.isStandard)
        #expect(settings.cardStyle == card)
    }

    @Test("Plus なら選んだカードの見た目で描く。カードだけを変えても、地の写真の板と上の端の覆いは足さない", arguments: AppearanceCardLook.allCases)
    func unlocked(look: AppearanceCardLook) {
        let card = AppearanceCardStyle(look: look, transparency: 0.7, isListTranslucent: true)
        let rendering = AppearanceRendering(settings: AppearanceSettings(cardStyle: card), isPlusUnlocked: true)
        #expect(rendering.card == card)
        #expect(!rendering.isStandard)
        #expect(!rendering.drawsPhotosOnGround)
        #expect(rendering.backgroundPhoto == nil)
        #expect(rendering.decoration == nil)
    }

    @Test("推しの写真の見た目は、推しがいない・写真の無い予定では推し色に戻す。ほかの見た目はそのまま")
    func resolvedLook() {
        let withPhoto = Oshi(name: "LUMINA", color: .pink, photoFileName: AppearanceFixtures.photoFileName)
        let withoutPhoto = Oshi(name: "ミナト", color: .navy)
        #expect(AppearanceCardLook.oshiPhoto.resolved(for: withPhoto) == .oshiPhoto)
        #expect(AppearanceCardLook.oshiPhoto.resolved(for: withoutPhoto) == .oshiColor)
        #expect(AppearanceCardLook.oshiPhoto.resolved(for: nil) == .oshiColor)
        for oshi in [withPhoto, withoutPhoto, nil] {
            #expect(AppearanceCardLook.glass.resolved(for: oshi) == .glass)
            #expect(AppearanceCardLook.oshiColor.resolved(for: oshi) == .oshiColor)
        }
    }

    @Test("見た目の名前を言語ごとに出す")
    func titles() {
        #expect(AppearanceCardLook.allCases.map { $0.title(locale: DomainFixtures.japanese) } == ["推し色", "ガラス", "推しの写真"])
        #expect(AppearanceCardLook.allCases.map { $0.title(locale: DomainFixtures.english) } == ["Member color", "Glass", "Oshi Photo"])
    }

    @Test("推しの写真はカードを埋めるように拡大し、横はまん中、縦は上から 22% の位置を合わせる")
    func photoFraming() {
        // 正方形の写真を横長のカードに敷く: 幅に合わせ、余る 140pt の 22% だけ上に出す
        let square = AppearanceCardPhotoFraming.frame(imageSize: CGSize(width: 1_000, height: 1_000), in: CGSize(width: 360, height: 220))
        #expect(square.size == CGSize(width: 360, height: 360))
        #expect(square.minX == 0)
        #expect(abs(square.minY - (-140 * 0.22)) < 0.0001)
        // 横長の写真: 高さに合わせ、横はまん中
        let wide = AppearanceCardPhotoFraming.frame(imageSize: CGSize(width: 2_000, height: 500), in: CGSize(width: 360, height: 220))
        #expect(wide.size == CGSize(width: 880, height: 220))
        #expect(wide.minX == -260)
        #expect(wide.minY == 0)
        // 大きさの無い写真はカードの大きさのまま
        let empty = AppearanceCardPhotoFraming.frame(imageSize: .zero, in: CGSize(width: 360, height: 220))
        #expect(empty == CGRect(x: 0, y: 0, width: 360, height: 220))
    }
}

@MainActor
struct AppearanceCardStoreTests {
    private let defaults: UserDefaults
    private let store: AppearanceStore

    init() throws {
        defaults = try AppearanceFixtures.makeDefaults()
        store = AppearanceStore(defaults: defaults, photos: OshiPhotoLibrary(directory: PhotoFixtures.temporaryDirectory()))
    }

    @Test("カードの見た目・透け具合・一覧のカードを変えると UserDefaults に書き、作り直しても読める")
    func cardStyleIsPersisted() {
        store.cardLook = .glass
        store.cardTransparency = 0.75
        store.isCardListTranslucent = true
        #expect(store.settings.cardStyle == AppearanceCardStyle(look: .glass, transparency: 0.75, isListTranslucent: true))
        #expect(AppearanceStore(defaults: defaults, photos: store.photos).settings == store.settings)

        store.cardTransparency = 5
        #expect(store.cardTransparency == 1)
        #expect(AppearanceStore(defaults: defaults, photos: store.photos).settings.cardStyle.transparency == 1)
    }

    @Test("カードの見た目は、ほかの着せ替えの設定を変えない")
    func cardStyleKeepsOtherSettings() {
        store.isDecorationEnabled = true
        store.appIconColor = .navy
        store.cardLook = .oshiPhoto
        #expect(store.settings.isDecorationEnabled)
        #expect(store.settings.appIconColor == .navy)
        #expect(store.rendering(isPlusUnlocked: true).card.look == .oshiPhoto)
        #expect(store.rendering(isPlusUnlocked: false).card == .default)
    }
}

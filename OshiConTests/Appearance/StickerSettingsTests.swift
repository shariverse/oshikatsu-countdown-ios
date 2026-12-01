//
//  StickerSettingsTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

struct StickerSettingsTests {
    private typealias Fixture = StickerPlacementFixtures

    private let minatoID = UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA") ?? UUID()
    private let luminaID = UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB") ?? UUID()

    private var homeCommon: StickerPlacementTarget {
        StickerPlacementTarget(screen: .home, scope: .common)
    }

    private func target(_ screen: StickerScreen, _ oshiID: UUID) -> StickerPlacementTarget {
        StickerPlacementTarget(screen: screen, scope: .oshi(oshiID))
    }

    /// クマ・ウサギ・ペンライトを棚に入れた設定。
    private func settingsWithShelf() -> AppearanceSettings {
        var settings = AppearanceSettings()
        for fileName in [Fixture.penlight, Fixture.rabbit, Fixture.bear] {
            settings.addShelfSticker(ShelfSticker(fileName: fileName))
        }
        return settings
    }

    @Test("棚は新しいものを先に足し、50 枚まで。置き場所の外を指す名前と、同じファイルは足さない")
    func shelfLimit() {
        var settings = AppearanceSettings()
        let added = [Fixture.bear, Fixture.rabbit, Fixture.bear, "../secret.png", "photo.jpg"].map { fileName in
            settings.addShelfSticker(ShelfSticker(fileName: fileName))
        }
        #expect(added == [true, true, false, false, false])
        #expect(settings.stickerShelf.map(\.fileName) == [Fixture.rabbit, Fixture.bear])

        var full = AppearanceSettings(stickerShelf: Fixture.shelf(count: 60))
        #expect(full.stickerShelf.count == StickerPlacementRules.maxShelfCount)
        #expect(full.isStickerShelfFull)
        let addedToFull = full.addShelfSticker(ShelfSticker(fileName: Fixture.bear))
        #expect(!addedToFull)
    }

    @Test("置き方は、棚に無いステッカーと同じ id の 2 枚目を外し、10 枚までにする。空にすると行き先ごと外す")
    func placementsAreNormalized() {
        var settings = settingsWithShelf()
        let bear = PlacedSticker(fileName: Fixture.bear)
        let unknown = PlacedSticker(fileName: "44444444-4444-4444-4444-444444444444.png")
        settings.setStickerPlacements([bear, unknown, bear], for: homeCommon)
        #expect(settings.stickerPlacements(for: homeCommon) == [bear])

        let many = (0..<15).map { _ in PlacedSticker(fileName: Fixture.rabbit) }
        settings.setStickerPlacements(many, for: homeCommon)
        #expect(settings.stickerPlacements(for: homeCommon) == Array(many.prefix(StickerPlacementRules.maxStickersPerTarget)))

        settings.setStickerPlacements([], for: homeCommon)
        #expect(settings.stickerPlacements.isEmpty)
    }

    @Test("推しの画面では、その推しの置き方があればそれだけ、無ければ共通の置き方。画面ごとに別々")
    func stickersFallBackToCommon() {
        var settings = settingsWithShelf()
        let common = [PlacedSticker(fileName: Fixture.bear)]
        let minato = [PlacedSticker(fileName: Fixture.rabbit), PlacedSticker(fileName: Fixture.penlight)]
        let detail = [PlacedSticker(fileName: Fixture.penlight)]
        settings.setStickerPlacements(common, for: homeCommon)
        settings.setStickerPlacements(minato, for: target(.home, minatoID))
        settings.setStickerPlacements(detail, for: StickerPlacementTarget(screen: .eventDetail, scope: .common))

        #expect(settings.stickers(on: .home, oshiID: nil) == common)
        #expect(settings.stickers(on: .home, oshiID: minatoID) == minato)
        #expect(settings.stickers(on: .home, oshiID: luminaID) == common)
        #expect(settings.stickers(on: .eventDetail, oshiID: minatoID) == detail)
        #expect(settings.stickerPlacements(for: target(.home, luminaID)).isEmpty)
    }

    @Test("棚から外すと、置いたものもすべての行き先から外す（ほかのステッカーは残す）")
    func removingFromShelfRemovesPlacements() {
        var settings = settingsWithShelf()
        let bear = PlacedSticker(fileName: Fixture.bear)
        let rabbit = PlacedSticker(fileName: Fixture.rabbit)
        settings.setStickerPlacements([bear, rabbit], for: homeCommon)
        settings.setStickerPlacements([PlacedSticker(fileName: Fixture.bear)], for: target(.eventDetail, minatoID))
        settings.removeShelfSticker(fileName: Fixture.bear)
        #expect(settings.shelfSticker(fileName: Fixture.bear) == nil)
        #expect(settings.stickerPlacements(for: homeCommon) == [rabbit])
        #expect(settings.stickerPlacements(for: target(.eventDetail, minatoID)).isEmpty)
        #expect(settings.stickerPlacements.count == 1)
    }

    @Test("推しの置き方を外すと、すべての画面のその推しの分だけを外す")
    func removingOshiPlacements() {
        var settings = settingsWithShelf()
        let common = [PlacedSticker(fileName: Fixture.bear)]
        let lumina = [PlacedSticker(fileName: Fixture.rabbit)]
        settings.setStickerPlacements(common, for: homeCommon)
        settings.setStickerPlacements([PlacedSticker(fileName: Fixture.rabbit)], for: target(.home, minatoID))
        settings.setStickerPlacements([PlacedSticker(fileName: Fixture.penlight)], for: target(.eventDetail, minatoID))
        settings.setStickerPlacements(lumina, for: target(.home, luminaID))
        settings.removeStickerPlacements(for: minatoID)
        #expect(settings.stickerPlacements == [homeCommon: common, target(.home, luminaID): lumina])
        #expect(settings.stickerShelf.count == 3)
    }

    @Test("ステッカーの棚と置き方と、棚に入れた同梱のステッカーを UserDefaults に書き、読み直しても同じ。空ならキーを消す")
    func persistence() throws {
        let defaults = try AppearanceFixtures.makeDefaults()
        var settings = settingsWithShelf()
        settings.setStickerPlacements([PlacedSticker(fileName: Fixture.bear, rotation: 30)], for: target(.home, minatoID))
        settings.markBundledStickerAdded("bear")
        settings.markBundledStickerAdded("uchiwa")
        settings.write(to: defaults)
        #expect(AppearanceSettings(defaults: defaults) == settings)
        #expect(defaults.stringArray(forKey: AppStorageKey.appearanceBundledStickers) == ["bear", "uchiwa"])

        AppearanceSettings().write(to: defaults)
        #expect(defaults.object(forKey: AppStorageKey.appearanceStickerShelf) == nil)
        #expect(defaults.object(forKey: AppStorageKey.appearanceStickerPlacements) == nil)
        #expect(defaults.object(forKey: AppStorageKey.appearanceBundledStickers) == nil)
    }

    @Test("同梱のステッカーを入れたことは、棚から外しても残す")
    func bundledStickerMarkSurvivesRemoval() {
        var settings = settingsWithShelf()
        settings.markBundledStickerAdded("bear")
        settings.removeShelfSticker(fileName: Fixture.bear)
        #expect(settings.addedBundledStickerIDs == ["bear"])
    }

    @Test("読むときは、棚に無いステッカーの置き方と、置き場所の外を指す棚の名前を使わない")
    func readingDropsDanglingPlacements() throws {
        let defaults = try AppearanceFixtures.makeDefaults()
        let shelf = [ShelfSticker(fileName: Fixture.bear), ShelfSticker(fileName: "../../etc.png")]
        defaults.set(try #require(StickerSettingsCoding.data(shelf: shelf)), forKey: AppStorageKey.appearanceStickerShelf)
        let bear = PlacedSticker(fileName: Fixture.bear)
        let placements = try #require(StickerSettingsCoding.data(placements: [
            homeCommon: [bear, PlacedSticker(fileName: Fixture.rabbit)]
        ]))
        defaults.set(placements, forKey: AppStorageKey.appearanceStickerPlacements)
        let settings = AppearanceSettings(defaults: defaults)
        #expect(settings.stickerShelf == [ShelfSticker(fileName: Fixture.bear)])
        #expect(settings.stickerPlacements == [homeCommon: [bear]])
    }

    @Test("Plus が使えるときだけ、画面と推しの置き方のステッカーを描く。画面を決めない（シェアのカード）なら描かない")
    func rendering() {
        var settings = settingsWithShelf()
        let common = [PlacedSticker(fileName: Fixture.bear)]
        let minato = [PlacedSticker(fileName: Fixture.rabbit)]
        settings.setStickerPlacements(common, for: homeCommon)
        settings.setStickerPlacements(minato, for: target(.home, minatoID))

        let home = AppearanceRendering(settings: settings, isPlusUnlocked: true, screen: .home)
        #expect(home.stickers == common)
        #expect(home.drawsPhotosOnGround)
        #expect(!home.isStandard)
        #expect(AppearanceRendering(settings: settings, isPlusUnlocked: true, oshiID: minatoID, screen: .home).stickers == minato)
        #expect(AppearanceRendering(settings: settings, isPlusUnlocked: true, screen: .eventDetail).stickers.isEmpty)
        #expect(AppearanceRendering(settings: settings, isPlusUnlocked: true).stickers.isEmpty)
        #expect(AppearanceRendering(settings: settings, isPlusUnlocked: false, screen: .home) == .standard)
    }

    @Test("試着の見本は Plus でなくてもステッカーを描き、ホームと予定の詳細の見本だけに置く")
    func previewRendering() throws {
        var settings = settingsWithShelf()
        settings.setStickerPlacements([PlacedSticker(fileName: Fixture.bear)], for: homeCommon)
        settings.setStickerPlacements(
            [PlacedSticker(fileName: Fixture.rabbit)],
            for: StickerPlacementTarget(screen: .eventDetail, scope: .common)
        )
        #expect(AppearancePreview.Kind.home.stickerScreen == .home)
        #expect(AppearancePreview.Kind.eventDetail.stickerScreen == .eventDetail)
        #expect(AppearancePreview.Kind.share.stickerScreen == nil)
        let now = DomainFixtures.date(2026, 12, 1)
        let content = AppearancePreview.content(events: [], oshis: [], today: CalendarDay(now, calendar: DomainFixtures.tokyo), now: now)
        let home = AppearancePreview.rendering(settings: settings, kind: .home, content: content)
        #expect(home.stickers.map(\.fileName) == [Fixture.bear])
        let detail = AppearancePreview.rendering(settings: settings, kind: .eventDetail, content: content)
        #expect(detail.stickers.map(\.fileName) == [Fixture.rabbit])
        #expect(AppearancePreview.rendering(settings: settings, kind: .share, content: content).stickers.isEmpty)
        #expect(AppearancePreview.rendering(settings: settings, kind: .home, content: content, isComparing: true) == .standard)
    }

    @Test("見本の読み上げと UI テストの口は、置いたステッカーの枚数を伝える。置いていなければ今までのまま")
    func accessibilityAndMarker() {
        let stickers = [PlacedSticker(fileName: Fixture.bear), PlacedSticker(fileName: Fixture.rabbit)]
        let rendering = AppearanceRendering(backgroundPhoto: nil, decoration: nil, stickers: stickers)
        let value = AppearancePreview.accessibilityValue(of: rendering, locale: DomainFixtures.japanese)
        #expect(value.hasSuffix("ステッカー 2 枚"))
        let english = AppearancePreview.accessibilityValue(of: rendering, locale: DomainFixtures.english)
        #expect(english.hasSuffix("2 stickers"))
        #expect(!AppearancePreview.accessibilityValue(of: .standard, locale: DomainFixtures.japanese).contains("ステッカー"))
        #expect(AppearanceUITestMarker.value(of: rendering) == "stickers:2")
        let decorated = AppearanceRendering(backgroundPhoto: nil, decoration: .default, stickers: stickers)
        #expect(AppearanceUITestMarker.value(of: decorated) == "decoration:circle:grid,stickers:2")
    }
}

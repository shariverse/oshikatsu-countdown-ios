//
//  StickerStoreTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

@MainActor
struct StickerStoreTests {
    private let defaults: UserDefaults
    private let stickers: StickerLibrary
    private let store: AppearanceStore

    init() throws {
        defaults = try AppearanceFixtures.makeDefaults()
        stickers = StickerLibrary(directory: PhotoFixtures.temporaryDirectory())
        store = AppearanceStore(
            defaults: defaults,
            photos: OshiPhotoLibrary(directory: PhotoFixtures.temporaryDirectory()),
            stickers: stickers
        )
    }

    private let png = Data([0x89, 0x50, 0x4E, 0x47])

    private func exists(_ fileName: String) -> Bool {
        FileManager.default.fileExists(atPath: stickers.url(for: fileName).path(percentEncoded: false))
    }

    private func stickerFiles() throws -> [String] {
        let path = stickers.directory.path(percentEncoded: false)
        guard FileManager.default.fileExists(atPath: path) else {
            return []
        }
        return try FileManager.default.contentsOfDirectory(atPath: path).sorted()
    }

    @Test("ステッカーを足すと PNG を保存して棚の先頭に入れ、作り直しても読める")
    func addSticker() async throws {
        let first = try #require(try await store.addSticker(pngData: png, hasOutline: true, hasShadow: false))
        let second = try #require(try await store.addSticker(pngData: png, hasOutline: false, hasShadow: true))
        #expect(store.stickerShelf == [second, first])
        #expect(!first.hasShadow && !second.hasOutline)
        #expect(exists(first.fileName) && exists(second.fileName))
        #expect(AppearanceStore(defaults: defaults, stickers: stickers).settings == store.settings)
    }

    @Test("棚がいっぱいなら、保存せずに nil を返す")
    func fullShelf() async throws {
        for _ in 0..<StickerPlacementRules.maxShelfCount {
            _ = try await store.addSticker(pngData: png, hasOutline: true, hasShadow: true)
        }
        let before = try stickerFiles()
        #expect(before.count == StickerPlacementRules.maxShelfCount)
        #expect(try await store.addSticker(pngData: png, hasOutline: true, hasShadow: true) == nil)
        #expect(try stickerFiles() == before)
    }

    @Test("棚から消すと、ファイルと、置いたものをすべての画面から消す。ほかのステッカーは残す")
    func deleteSticker() async throws {
        let bear = try #require(try await store.addSticker(pngData: png, hasOutline: true, hasShadow: true))
        let rabbit = try #require(try await store.addSticker(pngData: png, hasOutline: true, hasShadow: true))
        let home = StickerPlacementTarget(screen: .home, scope: .common)
        let detail = StickerPlacementTarget(screen: .eventDetail, scope: .oshi(UUID()))
        let rabbitPlaced = PlacedSticker(sticker: rabbit, centerX: 0.5, centerY: 0.5)
        store.setStickerPlacements([PlacedSticker(sticker: bear, centerX: 0.2, centerY: 0.3), rabbitPlaced], for: home)
        store.setStickerPlacements([PlacedSticker(sticker: bear, centerX: 0.5, centerY: 0.8)], for: detail)

        store.deleteSticker(fileName: bear.fileName)
        #expect(store.stickerShelf == [rabbit])
        #expect(store.stickerPlacements(for: home) == [rabbitPlaced])
        #expect(store.stickerPlacements(for: detail).isEmpty)
        #expect(try stickerFiles() == [rabbit.fileName])
        #expect(AppearanceStore(defaults: defaults, stickers: stickers).settings == store.settings)
        // 棚に無いものは消さない
        store.deleteSticker(fileName: bear.fileName)
        #expect(try stickerFiles() == [rabbit.fileName])
    }

    @Test("推しを削除すると、その推しのステッカーの置き方を消し、共通の置き方と棚は残す")
    func deletingOshiRemovesPlacements() async throws {
        let container = try OshiConStore.makeContainer(.inMemory)
        let editing = OshiEditing(
            store: OshiConStore(context: container.mainContext),
            photos: OshiPhotoLibrary(directory: PhotoFixtures.temporaryDirectory()),
            appearance: store
        )
        let now = DomainFixtures.date(2026, 12, 1)
        let minato = try #require(try await editing.save(current: nil, name: "ミナト", color: .navy, photoChange: .keep, now: now))
        let lumina = try #require(try await editing.save(current: nil, name: "LUMINA", color: .pink, photoChange: .keep, now: now))
        let bear = try #require(try await store.addSticker(pngData: png, hasOutline: true, hasShadow: true))
        let common = StickerPlacementTarget(screen: .home, scope: .common)
        let luminaHome = StickerPlacementTarget(screen: .home, scope: .oshi(lumina.id))
        let placed = PlacedSticker(sticker: bear, centerX: 0.5, centerY: 0.5)
        store.setStickerPlacements([placed], for: common)
        store.setStickerPlacements([placed], for: StickerPlacementTarget(screen: .home, scope: .oshi(minato.id)))
        store.setStickerPlacements([placed], for: StickerPlacementTarget(screen: .eventDetail, scope: .oshi(minato.id)))
        store.setStickerPlacements([placed], for: luminaHome)

        try editing.delete(oshiID: minato.id)
        #expect(store.settings.stickerPlacements == [common: [placed], luminaHome: [placed]])
        #expect(store.stickerShelf == [bear])
        #expect(exists(bear.fileName))
    }

    @Test("メモリ上のストアは、ステッカーを背景の写真の一時ディレクトリの中に置き、次に起動したときは空から始める")
    func volatileStoreStartsEmpty() async throws {
        let suiteName = "StickerStoreTests.\(UUID().uuidString)"
        let directory = PhotoFixtures.temporaryDirectory()
        let first = AppearanceStore.volatile(suiteName: suiteName, directory: directory)
        let sticker = try #require(try await first.addSticker(pngData: png, hasOutline: true, hasShadow: true))
        #expect(first.stickers.directory.path(percentEncoded: false).hasPrefix(directory.path(percentEncoded: false)))
        #expect(FileManager.default.fileExists(atPath: first.stickers.url(for: sticker.fileName).path(percentEncoded: false)))

        let second = AppearanceStore.volatile(suiteName: suiteName, directory: directory)
        #expect(second.stickerShelf.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: second.stickers.url(for: sticker.fileName).path(percentEncoded: false)))
    }
}

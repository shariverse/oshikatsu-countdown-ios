//
//  StickerLibraryTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

@MainActor
struct StickerLibraryTests {
    private let stickers = StickerLibrary(directory: PhotoFixtures.temporaryDirectory())

    private static func pngData() throws -> Data {
        let bounds = StickerPixelBounds(minX: 10, minY: 10, maxX: 50, maxY: 40)
        let image = StickerFixtures.image(width: 60, height: 50, subjectRect: bounds.rect)
        let mask = StickerFixtures.mask(width: 60, height: 50, opaque: bounds)
        // 縮めて読んでも左上の画素に被写体が混ざらないよう、余白を広く付ける
        let rendered = try #require(StickerRenderer.render(image: image, mask: mask, options: StickerExportOptions(paddingRatio: 0.5)))
        return try #require(StickerRenderer.pngData(from: rendered))
    }

    @Test("保存したステッカーを透過のまま読み、消せる")
    func saveLoadDelete() async throws {
        let fileName = try await stickers.save(pngData: Self.pngData())
        #expect(StickerLibrary.isValidFileName(fileName))
        let image = try #require(await stickers.loadImage(fileName: fileName, maxPixelLength: 20))
        #expect(max(image.width, image.height) == 20)
        #expect(image.alphaInfo != .none && image.alphaInfo != .noneSkipLast && image.alphaInfo != .noneSkipFirst)
        #expect(StickerFixtures.pixels(of: image).alpha(x: 0, y: 0) == 0)

        stickers.delete(fileName: fileName)
        #expect(!FileManager.default.fileExists(atPath: stickers.url(for: fileName).path(percentEncoded: false)))
        #expect(await stickers.loadImage(fileName: fileName, maxPixelLength: 20) == nil)
    }

    @Test(
        "保存で付けた名前でないファイル名は扱わない（ディレクトリの外を消さない）",
        arguments: ["../OshiCon.store", "sticker.png", "\(UUID().uuidString).jpg", "/\(UUID().uuidString).png", ""]
    )
    func rejectsUnexpectedFileName(fileName: String) async {
        #expect(!StickerLibrary.isValidFileName(fileName))
        #expect(await stickers.loadImage(fileName: fileName, maxPixelLength: 20) == nil)
    }

    @Test("無いステッカーを消しても何もしない")
    func deleteMissing() {
        let fileName = "\(UUID().uuidString).png"
        stickers.delete(fileName: fileName)
        #expect(!FileManager.default.fileExists(atPath: stickers.url(for: fileName).path(percentEncoded: false)))
    }

    @Test("ステッカーは App Group のコンテナの、推しの写真の隣（Stickers）に置く")
    func sharedDirectory() {
        #expect(StickerLibrary.shared.directory.lastPathComponent == "Stickers")
        let container = OshiPhotoLibrary.shared.directory.deletingLastPathComponent()
        #expect(StickerLibrary.shared.directory.deletingLastPathComponent() == container)
        #expect(AppearanceStore.forLaunch(usesInMemoryStore: false).stickers.directory == StickerLibrary.shared.directory)
    }

    @Test("メモリ上のストアでは、ステッカーを背景の写真の一時ディレクトリの中に置き、起動のたびに空にする")
    func volatileStore() async throws {
        let suiteName = "StickerLibraryTests.\(UUID().uuidString)"
        let directory = PhotoFixtures.temporaryDirectory()
        let first = AppearanceStore.volatile(suiteName: suiteName, directory: directory)
        #expect(first.stickers.directory == directory.appending(path: "Stickers", directoryHint: .isDirectory))
        let fileName = try await first.stickers.save(pngData: Self.pngData())
        #expect(FileManager.default.fileExists(atPath: first.stickers.url(for: fileName).path(percentEncoded: false)))

        let second = AppearanceStore.volatile(suiteName: suiteName, directory: directory)
        #expect(!FileManager.default.fileExists(atPath: second.stickers.url(for: fileName).path(percentEncoded: false)))
        let inMemory = AppearanceStore.forLaunch(usesInMemoryStore: true).stickers.directory
        #expect(inMemory.path().hasPrefix(AppearanceStore.inMemoryPhotosDirectory.path()))
        UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
    }
}

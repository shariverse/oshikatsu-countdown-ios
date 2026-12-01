//
//  BundledStickerTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
import ImageIO
@testable import OshiCon
import Testing

struct BundledStickerTests {
    @Test("同梱のステッカーは 4 つで、棚に並ぶ順はクマ・ウサギ・ペンライト・うちわ。id（一度配ったら変えない）と PNG の名前は重ならない")
    func catalog() {
        #expect(BundledSticker.all.map(\.id) == ["bear", "rabbit", "penlight", "uchiwa"])
        #expect(Set(BundledSticker.all.map(\.resourceName)).count == BundledSticker.all.count)
    }

    @Test("同梱の PNG はアプリに入っていて、作ったステッカーと同じ形（透過・長い辺 1024px・白いふちを描ける余白）にできる", arguments: BundledSticker.all)
    func shelfPNG(sticker: BundledSticker) async throws {
        #expect(sticker.url(in: .main) != nil)
        let data = try #require(await sticker.shelfPNGData(in: .main))
        let image = try Self.decode(data)
        #expect(max(image.width, image.height) == StickerExportOptions.defaultMaxPixelLength)
        let pixels = StickerFixtures.pixels(of: image)
        #expect(pixels.alpha(x: 0, y: 0) == 0)
        #expect(pixels.alpha(x: image.width - 1, y: image.height - 1) == 0)
        // 被写体の周りに、描くときに付ける白いふち（被写体の長い辺の 3%）より広い余白がある
        let alpha = (0..<(image.width * image.height)).map { pixels.bytes[$0 * 4 + 3] }
        let mask = try #require(StickerMask(width: image.width, height: image.height, alpha: alpha))
        let bounds = try #require(mask.bounds(threshold: StickerRenderer.boundsThreshold))
        let outlineWidth = Int((Double(max(bounds.width, bounds.height)) * StickerOutline.standard.widthRatio).rounded(.up))
        #expect(bounds.minX > outlineWidth)
        #expect(bounds.minY > outlineWidth)
        #expect(image.width - bounds.maxX > outlineWidth)
        #expect(image.height - bounds.maxY > outlineWidth)
    }

    @Test("同梱の PNG が無ければ、棚に入れる PNG を作らない")
    func missingResource() async {
        let missing = BundledSticker(id: "missing", resourceName: "BundledSticker-Missing")
        #expect(missing.url(in: .main) == nil)
        #expect(await missing.shelfPNGData(in: .main) == nil)
    }

    @Test("透過の画像は、画像の不透明度のまま、被写体の周りに棚の余白を付けて描き直す（なめらかな端が細らない）")
    func shelfImageFromTransparent() throws {
        // 200 × 120 の透明の画像の x 50〜149・y 10〜109 に、半分の不透明度の赤。
        // 余白は 100 × (0.04 + 0.03) = 7 画素なので、114 × 114 の x・y 7〜106 に被写体がある
        let image = StickerFixtures.transparentImage(
            width: 200,
            height: 120,
            subjectRect: CGRect(x: 50, y: 10, width: 100, height: 100),
            alpha: 128
        )
        let shelf = try #require(StickerRenderer.shelfImage(fromTransparent: image))
        #expect(shelf.width == 114)
        #expect(shelf.height == 114)
        let pixels = StickerFixtures.pixels(of: shelf)
        #expect(abs(Int(pixels.alpha(x: 57, y: 57)) - 128) <= 2)
        #expect(abs(Int(pixels.alpha(x: 7, y: 7)) - 128) <= 2)
        #expect(pixels.alpha(x: 6, y: 57) == 0)
        #expect(pixels.alpha(x: 107, y: 57) == 0)
    }

    @Test("透明なだけの画像は描き直さない")
    func emptyTransparentImage() {
        #expect(StickerRenderer.shelfImage(fromTransparent: StickerFixtures.transparentImage(width: 40, height: 40)) == nil)
    }

    @Test("同梱のステッカーは、端末のストアではいつも入れ、メモリ上のストアでは -bundledStickers のときだけ入れる")
    func launchArgument() {
        #expect(LaunchOptions.addsBundledStickers(arguments: []))
        #expect(LaunchOptions.addsBundledStickers(arguments: ["-bundledStickers"]))
        #expect(!LaunchOptions.addsBundledStickers(arguments: ["-useInMemoryStore"]))
        #expect(LaunchOptions.addsBundledStickers(arguments: ["-useInMemoryStore", "-bundledStickers"]))
    }

    static func decode(_ data: Data) throws -> CGImage {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }
}

@MainActor
struct BundledStickerStoreTests {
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

    /// 棚の先頭から `count` 枚のステッカーの画像の大きさ（4 つの絵は縦横の比が違うので、大きさでどの絵かを見分ける）。
    private func shelfSizes(count: Int = BundledSticker.all.count) throws -> [[Int]] {
        try store.stickerShelf.prefix(count).map { sticker in
            let image = try BundledStickerTests.decode(try Data(contentsOf: stickers.url(for: sticker.fileName)))
            return [image.width, image.height]
        }
    }

    private func expectedSizes(_ order: [BundledSticker]) async throws -> [[Int]] {
        var sizes: [[Int]] = []
        for sticker in order {
            let image = try BundledStickerTests.decode(try #require(await sticker.shelfPNGData(in: .main)))
            sizes.append([image.width, image.height])
        }
        return sizes
    }

    @Test("初めて入れると、同梱のステッカーを白いふち・影 ON で棚にこの順に並べ、入れたことを覚える")
    func addsBundledStickers() async throws {
        await store.addBundledStickers()
        #expect(store.stickerShelf.count == BundledSticker.all.count)
        #expect(store.stickerShelf.allSatisfy { $0.hasOutline && $0.hasShadow })
        #expect(try shelfSizes() == (try await expectedSizes(BundledSticker.all)))
        #expect(store.settings.addedBundledStickerIDs == Set(BundledSticker.all.map(\.id)))
        #expect(AppearanceStore(defaults: defaults, stickers: stickers).settings == store.settings)
    }

    @Test("2 回目からは入れず、棚から消した同梱のステッカーも入れ直さない")
    func addsOnlyOnce() async throws {
        await store.addBundledStickers()
        let shelf = store.stickerShelf
        await store.addBundledStickers()
        #expect(store.stickerShelf == shelf)

        let deleted = try #require(shelf.first)
        store.deleteSticker(fileName: deleted.fileName)
        await store.addBundledStickers()
        #expect(store.stickerShelf == Array(shelf.dropFirst()))
    }

    @Test("あとの版で足した絵だけを、棚の先頭に足す（作ったステッカーと入れてあった絵はそのまま）")
    func addsNewOnesLater() async throws {
        let made = try #require(try await store.addSticker(pngData: Data([0x89, 0x50, 0x4E, 0x47]), hasOutline: false, hasShadow: false))
        await store.addBundledStickers([.bear])
        await store.addBundledStickers()
        #expect(store.stickerShelf.count == 5)
        #expect(store.stickerShelf.last == made)
        // 作ったステッカー（PNG の頭だけの偽物）は読まず、先頭の同梱の 4 枚だけを見る
        #expect(try shelfSizes() == (try await expectedSizes([.rabbit, .penlight, .uchiwa, .bear])))
    }

    @Test("棚がいっぱいなら入れずに、入れたことにする（棚が空いても急に増えない）")
    func fullShelf() async throws {
        for _ in 0..<StickerPlacementRules.maxShelfCount {
            _ = try await store.addSticker(pngData: Data([0x89, 0x50, 0x4E, 0x47]), hasOutline: true, hasShadow: true)
        }
        let shelf = store.stickerShelf
        await store.addBundledStickers()
        #expect(store.stickerShelf == shelf)
        #expect(store.settings.addedBundledStickerIDs == Set(BundledSticker.all.map(\.id)))
    }

    @Test("同梱の PNG が読めないものは飛ばし、入れたことにしない")
    func skipsMissingResource() async throws {
        let missing = BundledSticker(id: "missing", resourceName: "BundledSticker-Missing")
        await store.addBundledStickers([.bear, missing])
        #expect(store.stickerShelf.count == 1)
        #expect(store.settings.addedBundledStickerIDs == ["bear"])
    }

    @Test("保存に失敗したら入れたことにせず、次にもう一度入れる")
    func retriesAfterSaveFailure() async throws {
        // 置き場所の親をファイルにして、ディレクトリを作れないようにする
        let parent = PhotoFixtures.temporaryDirectory()
        try FileManager.default.createDirectory(at: parent.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: parent)
        let broken = AppearanceStore(
            defaults: defaults,
            photos: OshiPhotoLibrary(directory: PhotoFixtures.temporaryDirectory()),
            stickers: StickerLibrary(directory: parent.appending(path: "Stickers", directoryHint: .isDirectory))
        )
        await broken.addBundledStickers()
        #expect(broken.stickerShelf.isEmpty)
        #expect(broken.settings.addedBundledStickerIDs.isEmpty)

        await store.addBundledStickers()
        #expect(store.stickerShelf.count == BundledSticker.all.count)
    }
}

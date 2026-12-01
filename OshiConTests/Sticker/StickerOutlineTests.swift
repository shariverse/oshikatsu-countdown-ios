//
//  StickerOutlineTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

/// 棚に保存するステッカー（ふちなし・ふちの余白あり）と、描くときに付ける白いふち。
struct StickerOutlineTests {
    /// 200×200 の写真の真ん中の 100×100 が被写体（赤）。
    private static let subject = StickerPixelBounds(minX: 50, minY: 50, maxX: 150, maxY: 150)
    private static let image = StickerFixtures.image(width: 200, height: 200, subjectRect: subject.rect)
    private static let mask = StickerFixtures.mask(width: 200, height: 200, opaque: subject)

    @Test("棚に保存するステッカーは、白いふちを付けたものと同じ大きさで、ふちを描かない")
    func shelfExportKeepsOutlineSpace() throws {
        let plain = try #require(StickerRenderer.render(image: Self.image, mask: Self.mask, options: .shelf))
        let outlineOptions = StickerExportOptions(outline: .standard)
        let outlined = try #require(StickerRenderer.render(image: Self.image, mask: Self.mask, options: outlineOptions))
        #expect(plain.width == outlined.width)
        #expect(plain.height == outlined.height)
        // 被写体のすぐ外（ふちの中）は、ふちを描かないので透明
        let pixels = StickerFixtures.pixels(of: plain)
        let margin = (plain.width - 100) / 2
        #expect(pixels.alpha(x: margin - 2, y: plain.height / 2) == 0)
        #expect(pixels.isOpaque(x: margin + 2, y: plain.height / 2, StickerFixtures.subject))
    }

    @Test("描くときに付ける白いふちは、大きさを変えず、書き出しで付けるふちと同じ所を白くする")
    func outlinedMatchesExport() throws {
        let plain = try #require(StickerRenderer.render(image: Self.image, mask: Self.mask, options: .shelf))
        let outlineOptions = StickerExportOptions(outline: .standard)
        let exported = try #require(StickerRenderer.render(image: Self.image, mask: Self.mask, options: outlineOptions))
        let outlined = try #require(StickerRenderer.outlined(plain))
        #expect(outlined.width == plain.width)
        #expect(outlined.height == plain.height)
        let drawn = StickerFixtures.pixels(of: outlined)
        let expected = StickerFixtures.pixels(of: exported)
        let margin = (plain.width - 100) / 2
        let middle = plain.height / 2
        // ふちの中（被写体の 2 画素外）は不透明な白、被写体は赤、隅は透明
        #expect(drawn.isOpaque(x: margin - 2, y: middle, [255, 255, 255]))
        #expect(drawn.isOpaque(x: margin + 2, y: middle, StickerFixtures.subject))
        #expect(drawn.alpha(x: 0, y: 0) == 0)
        // 書き出しで付けるふちと、どの画素も不透明度がほぼ同じ
        var maxDifference = 0
        for row in 0..<outlined.height {
            for column in 0..<outlined.width {
                maxDifference = max(maxDifference, abs(Int(drawn.alpha(x: column, y: row)) - Int(expected.alpha(x: column, y: row))))
            }
        }
        #expect(maxDifference <= 2)
    }

    @Test("被写体の画素が無い画像には、ふちを付けられない")
    func outlinedNeedsSubject() throws {
        let empty = try #require(StickerRenderer.render(image: Self.image, mask: Self.mask, options: .shelf))
        let transparent = try #require(CGContext(
            data: nil,
            width: empty.width,
            height: empty.height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )?.makeImage())
        #expect(StickerRenderer.outlined(transparent) == nil)
    }

    @Test("読む大きさは、要る画素以上のいちばん小さい段にし、1024 を超えない")
    func pixelLengthSteps() {
        #expect(StickerImageCache.pixelLength(side: 0, displayScale: 3) == 128)
        #expect(StickerImageCache.pixelLength(side: 50, displayScale: 3) == 256)
        #expect(StickerImageCache.pixelLength(side: 128, displayScale: 1) == 128)
        #expect(StickerImageCache.pixelLength(side: 200, displayScale: 3) == 768)
        #expect(StickerImageCache.pixelLength(side: 1_000, displayScale: 3) == 1_024)
        #expect(StickerImageCache.pixelLength(side: .infinity, displayScale: 3) == 128)
        #expect(StickerImageCache.pixelLength(side: 300, displayScale: .nan) == 384)
    }

    @Test("読んだ画像を覚えておき、ふちの有無で別に読む。読めないファイルは nil")
    func cacheLoadsOnce() async throws {
        let library = StickerLibrary(directory: PhotoFixtures.temporaryDirectory())
        let export = try #require(await StickerRenderer.export(image: Self.image, mask: Self.mask, options: .shelf))
        let fileName = try await library.save(pngData: export.pngData)
        let cache = StickerImageCache()

        let plain = try #require(await cache.image(fileName: fileName, hasOutline: false, pixelLength: 128, library: library))
        let again = try #require(await cache.image(fileName: fileName, hasOutline: false, pixelLength: 128, library: library))
        #expect(plain === again)
        #expect(max(plain.width, plain.height) <= 128)
        let outlined = try #require(await cache.image(fileName: fileName, hasOutline: true, pixelLength: 128, library: library))
        #expect(outlined !== plain)
        #expect(outlined.width == plain.width && outlined.height == plain.height)
        #expect(StickerFixtures.pixels(of: outlined).alpha(x: 4, y: 64) > StickerFixtures.pixels(of: plain).alpha(x: 4, y: 64))
        #expect(await cache.image(fileName: "missing.png", hasOutline: false, pixelLength: 128, library: library) == nil)
    }
}

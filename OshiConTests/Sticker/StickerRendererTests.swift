//
//  StickerRendererTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
import ImageIO
@testable import OshiCon
import Testing

struct StickerRendererTests {
    /// 120 × 80 の画像の、x 40〜79・y 20〜59 に赤い被写体。
    private static let subjectBounds = StickerPixelBounds(minX: 40, minY: 20, maxX: 80, maxY: 60)
    private static let image = StickerFixtures.image(width: 120, height: 80, subjectRect: subjectBounds.rect)
    private static let mask = StickerFixtures.mask(width: 120, height: 80, opaque: subjectBounds)

    @Test("被写体の周りに余白を付けて切り詰め、被写体は写真の色のまま、マスクの外は透明にする")
    func cutsOutSubject() throws {
        // 余白は 40 × 0.1 = 4 画素なので、48 × 48 の被写体が x・y 4〜43 にある
        let options = StickerExportOptions(paddingRatio: 0.1)
        let rendered = try #require(StickerRenderer.render(image: Self.image, mask: Self.mask, options: options))
        #expect(rendered.width == 48)
        #expect(rendered.height == 48)
        let pixels = StickerFixtures.pixels(of: rendered)
        #expect(pixels.isOpaque(x: 24, y: 24, StickerFixtures.subject))
        #expect(pixels.isOpaque(x: 4, y: 4, StickerFixtures.subject))
        #expect(pixels.isOpaque(x: 43, y: 43, StickerFixtures.subject))
        #expect(pixels.alpha(x: 2, y: 24) == 0)
        #expect(pixels.alpha(x: 45, y: 45) == 0)
    }

    @Test("マスクが半分の不透明度なら、半分透ける")
    func softMask() throws {
        let mask = StickerFixtures.mask(width: 120, height: 80, opaque: Self.subjectBounds, level: 128)
        let rendered = try #require(StickerRenderer.render(image: Self.image, mask: mask))
        let pixels = StickerFixtures.pixels(of: rendered)
        let alpha = Int(pixels.alpha(x: rendered.width / 2, y: rendered.height / 2))
        #expect(abs(alpha - 128) <= 2)
    }

    @Test("白いふちを付けると、被写体の周りのふちの太さの範囲が白く不透明になり、その外は透明")
    func outline() throws {
        // ふちは 40 × 0.1 = 4 画素、余白は 40 × (0.1 + 0.1) = 8 画素なので、被写体は x・y 8〜47
        let options = StickerExportOptions(paddingRatio: 0.1, outline: StickerOutline(widthRatio: 0.1))
        let rendered = try #require(StickerRenderer.render(image: Self.image, mask: Self.mask, options: options))
        #expect(rendered.width == 56)
        let pixels = StickerFixtures.pixels(of: rendered)
        #expect(pixels.isOpaque(x: 28, y: 28, StickerFixtures.subject))
        #expect(pixels.isOpaque(x: 8, y: 28, StickerFixtures.subject))
        #expect(pixels.isOpaque(x: 5, y: 28, [255, 255, 255], tolerance: 0))
        #expect(pixels.isOpaque(x: 28, y: 50, [255, 255, 255], tolerance: 0))
        #expect(pixels.alpha(x: 1, y: 28) == 0)
        #expect(pixels.alpha(x: 54, y: 54) == 0)
    }

    @Test("写真の端に接した被写体は、余白とふちを写真の外にはみ出して付ける（はみ出したところは透明か白いふち）")
    func subjectAtImageEdge() throws {
        let bounds = StickerPixelBounds(minX: 0, minY: 0, maxX: 40, maxY: 40)
        let image = StickerFixtures.image(width: 60, height: 60, subjectRect: bounds.rect)
        let mask = StickerFixtures.mask(width: 60, height: 60, opaque: bounds)
        let options = StickerExportOptions(paddingRatio: 0.1, outline: StickerOutline(widthRatio: 0.1))
        let rendered = try #require(StickerRenderer.render(image: image, mask: mask, options: options))
        #expect(rendered.width == 56)
        let pixels = StickerFixtures.pixels(of: rendered)
        #expect(pixels.isOpaque(x: 9, y: 9, StickerFixtures.subject))
        #expect(pixels.isOpaque(x: 5, y: 20, [255, 255, 255], tolerance: 0))
        #expect(pixels.alpha(x: 1, y: 20) == 0)
    }

    @Test("被写体が大きければ、長い辺を上限まで縮める")
    func downscales() throws {
        let bounds = StickerPixelBounds(minX: 50, minY: 50, maxX: 550, maxY: 350)
        let image = StickerFixtures.image(width: 600, height: 400, subjectRect: bounds.rect)
        let mask = StickerFixtures.mask(width: 600, height: 400, opaque: bounds)
        let rendered = try #require(StickerRenderer.render(image: image, mask: mask, options: StickerExportOptions(maxPixelLength: 100)))
        // 余白 20 画素で 540 × 340 を、長い辺 100 に縮める
        #expect(rendered.width == 100)
        #expect(rendered.height == 63)
        #expect(StickerFixtures.pixels(of: rendered).isOpaque(x: 50, y: 30, StickerFixtures.subject))
    }

    @Test("被写体の画素が無い・大きさの合わないマスクは書き出さない")
    func rejectsEmptyOrMismatchedMask() {
        #expect(StickerRenderer.render(image: Self.image, mask: StickerMask(width: 120, height: 80)) == nil)
        // しきい値より薄いにじみだけなら被写体に数えない
        #expect(StickerRenderer.render(image: Self.image, mask: StickerMask(width: 120, height: 80, fill: 7)) == nil)
        let narrower = StickerFixtures.mask(width: 60, height: 80, opaque: Self.subjectBounds)
        #expect(StickerRenderer.render(image: Self.image, mask: narrower) == nil)
    }

    @Test("透過の PNG に書き出す（アルファを持ち、位置情報などのメタデータは付けない）")
    func exportsPNG() async throws {
        let export = try #require(await StickerRenderer.export(image: Self.image, mask: Self.mask))
        let source = try #require(CGImageSourceCreateWithData(export.pngData as CFData, nil))
        #expect(CGImageSourceGetType(source) as String? == "public.png")
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(properties[kCGImagePropertyHasAlpha] as? Bool == true)
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == export.image.width)
        // Exif には色空間と大きさだけが入る（撮った日時・機種などは付けない）
        #expect(properties[kCGImagePropertyGPSDictionary] == nil)
        #expect(properties[kCGImagePropertyTIFFDictionary] == nil)
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        #expect(exif[kCGImagePropertyExifDateTimeOriginal] == nil)
        let decoded = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(StickerFixtures.pixels(of: decoded).alpha(x: 0, y: 0) == 0)
    }
}

struct StickerOutlineMaskTests {
    @Test("被写体の画素からの距離の 2 乗を、ユークリッド距離で求める")
    func squaredDistances() {
        var alpha = [UInt8](repeating: 0, count: 7 * 5)
        alpha[2 * 7 + 3] = 255
        let distances = StickerOutlineMask.squaredDistances(alpha: alpha, width: 7, height: 5)
        for row in 0..<5 {
            for column in 0..<7 {
                let expected = Double((column - 3) * (column - 3) + (row - 2) * (row - 2))
                #expect(distances[row * 7 + column] == expected, "(\(column), \(row))")
            }
        }
    }

    @Test("半分より薄い画素は被写体に数えず、被写体が無ければすべて無限に遠い")
    func noSubject() {
        let distances = StickerOutlineMask.squaredDistances(alpha: [UInt8](repeating: 127, count: 12), width: 4, height: 3)
        #expect(distances.count == 12)
        #expect(distances.allSatisfy { $0 == .infinity })
        #expect(StickerOutlineMask.squaredDistances(alpha: [0, 0], width: 3, height: 1).isEmpty)
    }

    @Test("ふちは太さの内側が不透明で、外の 1 画素でなめらかに透明になる")
    func levels() {
        var alpha = [UInt8](repeating: 0, count: 9)
        alpha[0] = 255
        let levels = StickerOutlineMask.levels(alpha: alpha, width: 9, height: 1, outlineWidth: 2)
        #expect(levels[0] == 255)
        #expect(levels[1] == 255)
        #expect(levels[2] == 128)
        #expect(levels[3] == 0)
        #expect(levels[8] == 0)
    }
}

//
//  StickerExportLayoutTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

struct StickerExportLayoutTests {
    @Test("被写体の範囲の周りに、長い辺の割合で余白を付けて切り詰める（小さければ拡大しない）")
    func padding() {
        let layout = StickerExportLayout(
            subjectBounds: StickerPixelBounds(minX: 10, minY: 20, maxX: 110, maxY: 70),
            options: StickerExportOptions(paddingRatio: 0.04)
        )
        #expect(layout.cropRect == CGRect(x: 6, y: 16, width: 108, height: 58))
        #expect(layout.outputWidth == 108)
        #expect(layout.outputHeight == 58)
        #expect(layout.scale == 1)
        #expect(layout.outlineWidth == 0)
    }

    @Test("白いふちを付けるときは、ふちの太さのぶんも余白を広げる")
    func outline() {
        let layout = StickerExportLayout(
            subjectBounds: StickerPixelBounds(minX: 10, minY: 20, maxX: 110, maxY: 70),
            options: StickerExportOptions(paddingRatio: 0.04, outline: StickerOutline(widthRatio: 0.03))
        )
        #expect(layout.cropRect == CGRect(x: 3, y: 13, width: 114, height: 64))
        #expect(abs(layout.outlineWidth - 3) < 0.000_001)
    }

    @Test("長い辺が上限を超えたら、縦横比のまま上限まで縮める（ふちも同じ割合で細くなる）")
    func downscale() {
        let layout = StickerExportLayout(
            subjectBounds: StickerPixelBounds(minX: 0, minY: 0, maxX: 2_000, maxY: 1_000),
            options: StickerExportOptions(maxPixelLength: 1_024, paddingRatio: 0.04, outline: .standard)
        )
        // 余白は 2000 × (0.04 + 0.03) = 140
        #expect(layout.cropRect == CGRect(x: -140, y: -140, width: 2_280, height: 1_280))
        #expect(layout.outputWidth == 1_024)
        #expect(layout.outputHeight == 575)
        #expect(abs(layout.scale - 1_024.0 / 2_280) < 0.000_001)
        #expect(abs(layout.outlineWidth - 60 * 1_024.0 / 2_280) < 0.000_001)
    }

    @Test("余白は 1 画素以上付ける")
    func minimumMargin() {
        let layout = StickerExportLayout(
            subjectBounds: StickerPixelBounds(minX: 5, minY: 5, maxX: 6, maxY: 6),
            options: StickerExportOptions(paddingRatio: 0)
        )
        #expect(layout.cropRect == CGRect(x: 4, y: 4, width: 3, height: 3))
    }

    @Test("余白とふちの割合は、負の値・NaN を 0、1 より大きい値を 1 にする")
    func clampsRatios() {
        let bounds = StickerPixelBounds(minX: 0, minY: 0, maxX: 10, maxY: 10)
        let invalidOptions = StickerExportOptions(paddingRatio: .nan, outline: StickerOutline(widthRatio: -1))
        let invalid = StickerExportLayout(subjectBounds: bounds, options: invalidOptions)
        #expect(invalid.cropRect == CGRect(x: -1, y: -1, width: 12, height: 12))
        #expect(invalid.outlineWidth == 0)
        let huge = StickerExportLayout(subjectBounds: bounds, options: StickerExportOptions(paddingRatio: 50))
        #expect(huge.cropRect == CGRect(x: -10, y: -10, width: 30, height: 30))
    }

    @Test("作業用の画像を描く矩形は、切り詰める範囲の左上が書き出す画像の左上に来る位置（y が上向きの座標）")
    func imageRect() {
        let layout = StickerExportLayout(
            subjectBounds: StickerPixelBounds(minX: 10, minY: 20, maxX: 110, maxY: 70),
            options: StickerExportOptions(paddingRatio: 0.04)
        )
        // 範囲の左上 (6, 16) が書き出す画像の左上（y が上向きで y = 58）に来る
        let rect = layout.imageRect(imageWidth: 200, imageHeight: 100)
        #expect(rect == CGRect(x: -6, y: -26, width: 200, height: 100))
        #expect(rect.maxY - 16 == CGFloat(layout.outputHeight))
    }
}

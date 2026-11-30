//
//  StickerBrushTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

struct StickerBrushTests {
    /// 中心の線から画素の中心までの距離。
    private static func distance(column: Int, row: Int, to point: CGPoint) -> CGFloat {
        hypot(CGFloat(column) + 0.5 - point.x, CGFloat(row) + 0.5 - point.y)
    }

    @Test("1 点の筆跡は丸。半径の外は覆わず、ぼかしの幅より内側はすべて覆う", arguments: [0.0, 0.5, 1.0])
    func dot(softness: CGFloat) {
        let center = CGPoint(x: 16, y: 16)
        let stroke = StickerBrushStroke(mode: .erase, points: [center], diameter: 16, softness: softness)
        let coverage = StickerStrokeCoverage(stroke: stroke, width: 32, height: 32)
        for row in 0..<32 {
            for column in 0..<32 {
                let distance = Self.distance(column: column, row: row, to: center)
                let level = coverage.levels[row * 32 + column]
                if distance >= stroke.radius {
                    #expect(level == 0, "(\(column), \(row)) は半径の外")
                } else if distance <= stroke.radius - stroke.featherWidth {
                    #expect(level == 255, "(\(column), \(row)) はぼかしの内側")
                }
            }
        }
        #expect(coverage.bounds == StickerPixelBounds(minX: 8, minY: 8, maxX: 24, maxY: 24))
    }

    @Test("ふちは中心から離れるほど薄くなり、ぼかしを強くするとふちの近くが薄くなる")
    func softEdge() {
        let center = CGPoint(x: 20, y: 20.5)
        let hard = StickerStrokeCoverage(
            stroke: StickerBrushStroke(mode: .erase, points: [center], diameter: 30, softness: 0),
            width: 40,
            height: 40
        )
        let soft = StickerStrokeCoverage(
            stroke: StickerBrushStroke(mode: .erase, points: [center], diameter: 30, softness: 1),
            width: 40,
            height: 40
        )
        let hardRow = Array(hard.levels[(20 * 40 + 20)..<(20 * 40 + 40)])
        let softRow = Array(soft.levels[(20 * 40 + 20)..<(20 * 40 + 40)])
        #expect(zip(softRow, softRow.dropFirst()).allSatisfy { $0 >= $1 })
        #expect(zip(hardRow, hardRow.dropFirst()).allSatisfy { $0 >= $1 })
        // 中心から 10 画素（半径 15 の 2/3）: くっきりなら覆い、ぼかすと半分より薄い
        #expect(hardRow[10] == 255)
        #expect(softRow[10] > 0 && softRow[10] < 128)
    }

    @Test("離れた点の間も線で結び、すき間を空けない")
    func connectsPoints() {
        let stroke = StickerBrushStroke(mode: .erase, points: [CGPoint(x: 2, y: 10), CGPoint(x: 60, y: 10.5)], diameter: 6, softness: 0)
        let coverage = StickerStrokeCoverage(stroke: stroke, width: 64, height: 20)
        for column in 2..<60 {
            #expect(coverage.levels[10 * 64 + column] == 255, "(\(column), 10) にすき間")
        }
        #expect(coverage.levels[2 * 64 + 30] == 0)
    }

    @Test("線分を 1 つずつ足すと、まるごと足したものと同じになる")
    func incrementalMatchesWhole() {
        let points = [CGPoint(x: 5, y: 5), CGPoint(x: 30, y: 12), CGPoint(x: 18, y: 40), CGPoint(x: 44, y: 44)]
        let stroke = StickerBrushStroke(mode: .restore, points: points, diameter: 9, softness: 0.6)
        var incremental = StickerStrokeCoverage(width: 50, height: 50)
        for (start, end) in zip(points, points.dropFirst()) {
            incremental.addSegment(from: start, to: end, of: stroke)
        }
        #expect(incremental == StickerStrokeCoverage(stroke: stroke, width: 50, height: 50))
    }

    @Test("同じ筆跡の中で重なっても濃くならない（行って戻っても 1 回なぞったのと同じ）")
    func overlapDoesNotAccumulate() {
        let once = StickerBrushStroke(mode: .erase, points: [CGPoint(x: 5, y: 10), CGPoint(x: 30, y: 10)], diameter: 10, softness: 1)
        var twice = once
        twice.points.append(CGPoint(x: 5, y: 10))
        #expect(StickerStrokeCoverage(stroke: once, width: 40, height: 20) == StickerStrokeCoverage(stroke: twice, width: 40, height: 20))
    }

    @Test("画像からはみ出した筆跡は、画像の中だけを覆う。点が無い・画像の外だけなら何も覆わない")
    func clipsToImage() {
        let partly = StickerStrokeCoverage(
            stroke: StickerBrushStroke(mode: .erase, points: [CGPoint(x: -10, y: 5), CGPoint(x: 5, y: 5)], diameter: 6, softness: 0),
            width: 20,
            height: 10
        )
        #expect(partly.bounds == StickerPixelBounds(minX: 0, minY: 2, maxX: 8, maxY: 8))
        let outside = StickerStrokeCoverage(
            stroke: StickerBrushStroke(mode: .erase, points: [CGPoint(x: -30, y: -30)], diameter: 6, softness: 0),
            width: 20,
            height: 10
        )
        #expect(outside.bounds == nil)
        #expect(outside.levels.allSatisfy { $0 == 0 })
        let noPoints = StickerBrushStroke(mode: .erase, points: [], diameter: 6, softness: 0)
        let empty = StickerStrokeCoverage(stroke: noPoints, width: 20, height: 10)
        #expect(empty.bounds == nil)
        let invalid = StickerStrokeCoverage(
            stroke: StickerBrushStroke(mode: .erase, points: [CGPoint(x: CGFloat.nan, y: 5)], diameter: 6, softness: 0),
            width: 20,
            height: 10
        )
        #expect(invalid.bounds == nil)
    }

    @Test("とても大きい座標・太さでも落ちず、画像の中だけを覆う")
    func hugeValues() {
        let far = StickerStrokeCoverage(
            stroke: StickerBrushStroke(mode: .erase, points: [CGPoint(x: 1e300, y: 1e300)], diameter: 6, softness: 0),
            width: 20,
            height: 10
        )
        #expect(far.bounds == nil)
        let wide = StickerStrokeCoverage(
            stroke: StickerBrushStroke(mode: .erase, points: [CGPoint(x: 10, y: 5)], diameter: 1e300, softness: 0.5),
            width: 20,
            height: 10
        )
        #expect(wide.bounds == StickerPixelBounds(minX: 0, minY: 0, maxX: 20, maxY: 10))
        #expect(wide.levels.allSatisfy { $0 > 0 })
    }

    @Test("太さとぼかしは、範囲の外の値を収める")
    func clampsParameters() {
        let thin = StickerBrushStroke(mode: .erase, points: [], diameter: 0, softness: -1)
        #expect(thin.radius == 0.5)
        #expect(thin.featherWidth == 1)
        let invalid = StickerBrushStroke(mode: .erase, points: [], diameter: .nan, softness: .nan)
        #expect(invalid.radius == 0.5)
        #expect(invalid.featherWidth == 1)
        let soft = StickerBrushStroke(mode: .erase, points: [], diameter: 40, softness: 3)
        #expect(soft.featherWidth == 20)
    }

    @Test("消すは不透明度を覆う割合だけ下げ、戻すは残りを覆う割合だけ上げる")
    func blend() {
        #expect(StickerMask.blend(255, coverage: 255, mode: .erase) == 0)
        #expect(StickerMask.blend(200, coverage: 0, mode: .erase) == 200)
        #expect(StickerMask.blend(200, coverage: 128, mode: .erase) == 100)
        #expect(StickerMask.blend(0, coverage: 255, mode: .erase) == 0)
        #expect(StickerMask.blend(0, coverage: 255, mode: .restore) == 255)
        #expect(StickerMask.blend(100, coverage: 0, mode: .restore) == 100)
        #expect(StickerMask.blend(0, coverage: 128, mode: .restore) == 128)
        #expect(StickerMask.blend(255, coverage: 128, mode: .restore) == 255)
    }

    @Test("筆跡を重ねると、覆ったところだけが変わる。大きさが違う筆跡は重ねない")
    func applyToMask() {
        let mask = StickerMask(width: 20, height: 20, fill: 255)
        let stroke = StickerBrushStroke(mode: .erase, points: [CGPoint(x: 10, y: 10)], diameter: 8, softness: 0)
        let erased = mask.applying(StickerStrokeCoverage(stroke: stroke, width: 20, height: 20), mode: .erase)
        #expect(erased[9, 9] == 0)
        #expect(erased[0, 0] == 255)
        #expect(erased[19, 19] == 255)
        #expect(mask.applying(StickerStrokeCoverage(stroke: stroke, width: 10, height: 20), mode: .erase) == mask)
    }
}

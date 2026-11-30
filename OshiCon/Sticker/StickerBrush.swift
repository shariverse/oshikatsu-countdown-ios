//
//  StickerBrush.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 手直しのブラシの働き。
nonisolated enum StickerBrushMode: String, CaseIterable, Sendable {
    /// なぞったところを透明にする（自動の切り抜きに入ってしまった背景を消す）。
    case erase
    /// なぞったところを不透明にする（自動の切り抜きで欠けた被写体を戻す。被写体が見つからなかった写真で、手で塗って切り抜く）。
    case restore
}

/// 手直しのブラシの筆跡 1 本（指を置いてから離すまで）。
nonisolated struct StickerBrushStroke: Equatable, Sendable {
    /// 筆の太さ（直径）の下限（画素）。
    static let minimumDiameter: CGFloat = 1

    var mode: StickerBrushMode
    /// 筆の通った点（作業用の画像の座標。左上が原点）。続く 2 点の間は線で結ぶ。1 点なら丸を 1 つ置く。
    var points: [CGPoint]
    /// 筆の太さ（直径。作業用の画像の画素）。画面の大きさから画素に直すのは画面の側。`minimumDiameter` より細ければ `minimumDiameter`。
    var diameter: CGFloat
    /// ふちのぼかし（0〜1。範囲の外は収める）。0 はくっきり（ふちの 1 画素だけなめらかにする）、1 は中心から外へなだらかに薄くなる。
    var softness: CGFloat

    init(mode: StickerBrushMode, points: [CGPoint], diameter: CGFloat, softness: CGFloat) {
        self.mode = mode
        self.points = points
        self.diameter = diameter
        self.softness = softness
    }

    /// 筆の半径（画素）。
    var radius: CGFloat {
        max(diameter.isFinite ? diameter : Self.minimumDiameter, Self.minimumDiameter) / 2
    }

    /// ふちを薄くしていく幅（画素）。1 画素より狭くはしない（ふちのぎざぎざを防ぐ）。
    var featherWidth: CGFloat {
        let clampedSoftness = softness.isFinite ? min(max(softness, 0), 1) : 0
        return max(radius * clampedSoftness, 1)
    }
}

/// 筆跡が画素を覆う割合（0〜255）。画面で描いている途中の筆跡を、少しずつ足しながら見せるのにも使う。
///
/// 画素の中心から筆の通った線分までの距離で決め、半径の内側の `featherWidth` の幅で 255 から 0 へなめらかに下げる。
/// 線分ごとに、外接矩形の中の画素だけを計算し、大きいほうを残して重ねる（同じ筆跡の中で重なったところが濃くならない）。
nonisolated struct StickerStrokeCoverage: Equatable, Sendable {
    let width: Int
    let height: Int
    /// 画素ごとの覆う割合（`width × height` 個。左上から行ごと）。
    private(set) var levels: [UInt8]
    /// 覆った画素の範囲。何も覆っていなければ nil。
    private(set) var bounds: StickerPixelBounds?

    /// 何も覆っていない筆跡。
    init(width: Int, height: Int) {
        self.width = max(width, 1)
        self.height = max(height, 1)
        levels = [UInt8](repeating: 0, count: self.width * self.height)
    }

    /// 筆跡 `stroke` が覆う割合。
    init(stroke: StickerBrushStroke, width: Int, height: Int) {
        self.init(width: width, height: height)
        add(stroke)
    }

    /// 筆跡をまるごと足す。
    mutating func add(_ stroke: StickerBrushStroke) {
        guard let first = stroke.points.first else {
            return
        }
        guard stroke.points.count > 1 else {
            addSegment(from: first, to: first, radius: stroke.radius, featherWidth: stroke.featherWidth)
            return
        }
        for (start, end) in zip(stroke.points, stroke.points.dropFirst()) {
            addSegment(from: start, to: end, radius: stroke.radius, featherWidth: stroke.featherWidth)
        }
    }

    /// 描いている途中の筆跡に、点 `start` から `end` までの線分を足す（`stroke` は太さとぼかしに使う）。
    /// 筆跡の続く 2 点ごとに足していくと、`add(_:)` でまるごと足したものと同じになる。
    mutating func addSegment(from start: CGPoint, to end: CGPoint, of stroke: StickerBrushStroke) {
        addSegment(from: start, to: end, radius: stroke.radius, featherWidth: stroke.featherWidth)
    }

    private mutating func addSegment(from start: CGPoint, to end: CGPoint, radius: CGFloat, featherWidth: CGFloat) {
        guard start.x.isFinite, start.y.isFinite, end.x.isFinite, end.y.isFinite,
              let segmentBounds = pixelBounds(from: start, to: end, radius: radius) else {
            return
        }
        let segment = Segment(start: start, end: end)
        let radiusSquared = radius * radius
        let width = width
        levels.withUnsafeMutableBufferPointer { buffer in
            for row in segmentBounds.minY..<segmentBounds.maxY {
                let centerY = CGFloat(row) + 0.5
                for column in segmentBounds.minX..<segmentBounds.maxX {
                    let distanceSquared = segment.distanceSquared(to: CGPoint(x: CGFloat(column) + 0.5, y: centerY))
                    guard distanceSquared < radiusSquared else {
                        continue
                    }
                    let level = Self.level(distance: distanceSquared.squareRoot(), radius: radius, featherWidth: featherWidth)
                    let index = row * width + column
                    if level > buffer[index] {
                        buffer[index] = level
                    }
                }
            }
        }
        bounds = bounds.map { $0.union(segmentBounds) } ?? segmentBounds
    }

    /// 線分を半径 `radius` で太らせた範囲にかかる画素（画像の中だけ）。画像にかからなければ nil。
    private func pixelBounds(from start: CGPoint, to end: CGPoint, radius: CGFloat) -> StickerPixelBounds? {
        // 画像の範囲に収めてから整数にする（とても大きい座標や太さでも Int に収まるように）
        func index(_ value: CGFloat, limit: Int) -> Int {
            Int(min(max(value, 0), CGFloat(limit)))
        }
        let minX = index((min(start.x, end.x) - radius).rounded(.down), limit: width)
        let minY = index((min(start.y, end.y) - radius).rounded(.down), limit: height)
        let maxX = index((max(start.x, end.x) + radius).rounded(.up), limit: width)
        let maxY = index((max(start.y, end.y) + radius).rounded(.up), limit: height)
        guard minX < maxX, minY < maxY else {
            return nil
        }
        return StickerPixelBounds(minX: minX, minY: minY, maxX: maxX, maxY: maxY)
    }

    /// 筆の中心の線から `distance` 離れた画素を覆う割合。半径の内側 `featherWidth` の幅で、255 から 0 へなめらか（smoothstep）に下げる。
    static func level(distance: CGFloat, radius: CGFloat, featherWidth: CGFloat) -> UInt8 {
        let ramp = min(max((radius - distance) / featherWidth, 0), 1)
        let smooth = ramp * ramp * (3 - 2 * ramp)
        return UInt8((smooth * 255).rounded())
    }

    /// 筆の通った線分。
    private struct Segment {
        let start: CGPoint
        let deltaX: CGFloat
        let deltaY: CGFloat
        let lengthSquared: CGFloat

        init(start: CGPoint, end: CGPoint) {
            self.start = start
            deltaX = end.x - start.x
            deltaY = end.y - start.y
            lengthSquared = deltaX * deltaX + deltaY * deltaY
        }

        /// 点 `point` から線分までの距離の 2 乗。
        func distanceSquared(to point: CGPoint) -> CGFloat {
            let offsetX = point.x - start.x
            let offsetY = point.y - start.y
            guard lengthSquared > 0 else {
                return offsetX * offsetX + offsetY * offsetY
            }
            let along = min(max((offsetX * deltaX + offsetY * deltaY) / lengthSquared, 0), 1)
            let nearestX = offsetX - along * deltaX
            let nearestY = offsetY - along * deltaY
            return nearestX * nearestX + nearestY * nearestY
        }
    }
}

nonisolated extension StickerMask {
    /// 筆跡 `coverage` を重ねる。消すは不透明度を覆う割合だけ下げ（a × (1 − c)）、戻すは残りを覆う割合だけ上げる（a + (1 − a) × c）。
    /// 大きさが違えば何もしない。
    mutating func apply(_ coverage: StickerStrokeCoverage, mode: StickerBrushMode) {
        guard coverage.width == width, coverage.height == height, let bounds = coverage.bounds else {
            return
        }
        let width = width
        withUnsafeMutableAlpha { target in
            coverage.levels.withUnsafeBufferPointer { source in
                for row in bounds.minY..<bounds.maxY {
                    for index in (row * width + bounds.minX)..<(row * width + bounds.maxX) where source[index] > 0 {
                        target[index] = Self.blend(target[index], coverage: source[index], mode: mode)
                    }
                }
            }
        }
    }

    /// 筆跡 `coverage` を重ねたマスク。
    func applying(_ coverage: StickerStrokeCoverage, mode: StickerBrushMode) -> Self {
        var result = self
        result.apply(coverage, mode: mode)
        return result
    }

    /// 不透明度 `level` に、覆う割合 `coverage` の筆跡を重ねた不透明度（四捨五入）。
    static func blend(_ level: UInt8, coverage: UInt8, mode: StickerBrushMode) -> UInt8 {
        let current = UInt32(level)
        let amount = UInt32(coverage)
        switch mode {
        case .erase:
            return UInt8((current * (255 - amount) + 127) / 255)
        case .restore:
            return UInt8(current + ((255 - current) * amount + 127) / 255)
        }
    }
}

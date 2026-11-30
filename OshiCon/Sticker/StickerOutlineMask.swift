//
//  StickerOutlineMask.swift
//  OshiCon
//

import Foundation

/// ステッカーの白いふちの不透明度を作る。
///
/// 被写体（不透明度が半分以上の画素）からの距離をユークリッド距離変換（Felzenszwalb と Huttenlocher の方法。画素の数に比例する手間）で求め、
/// 太さ `width` の内側を不透明、外の 1 画素でなめらかに透明にする。
nonisolated enum StickerOutlineMask {
    /// 被写体とみなす不透明度。
    static let insideThreshold: UInt8 = 128

    /// 不透明度 `alpha`（幅 `width`・高さ `height`。左上から行ごと）の被写体の周りに、太さ `outlineWidth`（画素）のふちを付けた不透明度。
    static func levels(alpha: [UInt8], width: Int, height: Int, outlineWidth: CGFloat) -> [UInt8] {
        let distances = squaredDistances(alpha: alpha, width: width, height: height)
        return distances.map { squared in
            let coverage = min(max(outlineWidth + 0.5 - squared.squareRoot(), 0), 1)
            return UInt8((coverage * 255).rounded())
        }
    }

    /// 画素ごとの、いちばん近い被写体の画素までの距離の 2 乗。被写体が無ければすべて `.infinity`。
    static func squaredDistances(alpha: [UInt8], width: Int, height: Int) -> [Double] {
        guard width > 0, height > 0, alpha.count == width * height else {
            return []
        }
        // 1 次元の変換で「無限に遠い」に使う値。足し引きしても桁が落ちない大きさにする
        let far = 1e20
        var grid = alpha.map { $0 >= insideThreshold ? 0 : far }
        var line = [Double](repeating: 0, count: max(width, height))
        // 列ごと、次に行ごとに 1 次元の変換をかける
        for column in 0..<width {
            for row in 0..<height {
                line[row] = grid[row * width + column]
            }
            let transformed = transform(Array(line[0..<height]))
            for row in 0..<height {
                grid[row * width + column] = transformed[row]
            }
        }
        for row in 0..<height {
            let start = row * width
            let transformed = transform(Array(grid[start..<(start + width)]))
            grid.replaceSubrange(start..<(start + width), with: transformed)
        }
        return grid.map { $0 >= far ? .infinity : $0 }
    }

    /// 1 次元の距離変換。`values[q]` を高さとする放物線 (p − q)² + values[q] の下側の包絡線を、各点 p で読む。
    private static func transform(_ values: [Double]) -> [Double] {
        let count = values.count
        guard count > 0 else {
            return []
        }
        var vertices = [Int](repeating: 0, count: count)
        var boundaries = [Double](repeating: 0, count: count + 1)
        var hullSize = 0
        boundaries[0] = -.infinity
        boundaries[1] = .infinity
        for index in 1..<count {
            var crossing = intersection(values, index, vertices[hullSize])
            while crossing <= boundaries[hullSize] {
                hullSize -= 1
                crossing = intersection(values, index, vertices[hullSize])
            }
            hullSize += 1
            vertices[hullSize] = index
            boundaries[hullSize] = crossing
            boundaries[hullSize + 1] = .infinity
        }
        var result = [Double](repeating: 0, count: count)
        var hullIndex = 0
        for position in 0..<count {
            while boundaries[hullIndex + 1] < Double(position) {
                hullIndex += 1
            }
            let offset = Double(position - vertices[hullIndex])
            result[position] = offset * offset + values[vertices[hullIndex]]
        }
        return result
    }

    /// 点 `first` と `second` の放物線が交わる位置。
    private static func intersection(_ values: [Double], _ first: Int, _ second: Int) -> Double {
        let firstPosition = Double(first)
        let secondPosition = Double(second)
        let numerator = (values[first] + firstPosition * firstPosition) - (values[second] + secondPosition * secondPosition)
        return numerator / (2 * firstPosition - 2 * secondPosition)
    }
}

//
//  OshiPhotoDecorationScatterTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

/// 飾りの「ちらす」並べ方（`OshiPhotoDecorationLayout.items(in:amount:arrangement:)` の `.scatter`）。
struct OshiPhotoDecorationScatterTests {
    /// iPhone の縦・横と、iPad の縦・横の地の大きさ（pt）。
    nonisolated static let sizes = [
        CGSize(width: 390, height: 844),
        CGSize(width: 844, height: 390),
        CGSize(width: 1_032, height: 1_376),
        CGSize(width: 1_376, height: 1_032)
    ]

    private static func items(in size: CGSize, amount: Double) -> [OshiPhotoDecorationLayout.Item] {
        OshiPhotoDecorationLayout.items(in: size, amount: amount, arrangement: .scatter)
    }

    /// ならべるときの、`row` 行 `column` 列の枠の中心。
    private static func gridCenter(row: Int, column: Int, amount: Double) -> CGPoint {
        let spacing = OshiPhotoDecorationLayout.spacing(amount: amount)
        let rowSpacing = spacing * sqrt(3) / 2
        let shift = row.isMultiple(of: 2) ? 0 : spacing / 2
        return CGPoint(x: CGFloat(column) * spacing - spacing / 2 + shift, y: CGFloat(row) * rowSpacing - rowSpacing / 2)
    }

    @Test("決まった種から決めるので、何度求めても同じ（描くたびに変わらない）", arguments: sizes)
    func deterministic(size: CGSize) {
        for amount in [0.0, 0.25, 1.0] {
            let first = Self.items(in: size, amount: amount)
            let second = Self.items(in: size, amount: amount)
            #expect(first == second)
        }
    }

    @Test("決まった値は、端末・起動によらず同じ（種と求め方を変えると、すべての人の散らし方が変わる）")
    func unitRandomIsPinned() {
        #expect(OshiPhotoDecorationLayout.unitRandom(row: 0, column: 0, channel: 0) == 0.9875478193445132)
        #expect(OshiPhotoDecorationLayout.unitRandom(row: 3, column: -1, channel: 2) == 0.43883563860248487)
        var values: [Double] = []
        for row in 0..<20 {
            for column in -1..<20 {
                for channel in UInt64(0)..<4 {
                    values.append(OshiPhotoDecorationLayout.unitRandom(row: row, column: column, channel: channel))
                }
            }
        }
        #expect(values.allSatisfy { (0..<1).contains($0) })
        // 近い入力からも散らばった値になる（平均はおよそ 0.5、同じ値はほとんど無い）
        let mean = values.reduce(0, +) / Double(values.count)
        #expect(abs(mean - 0.5) < 0.05, "\(mean)")
        #expect(Set(values).count == values.count)
    }

    @Test("画面の大きさや向きが変わっても、同じ行と列の枠は同じ位置・大きさ・傾き")
    func stableAcrossSizes() {
        let portrait = Self.items(in: CGSize(width: 390, height: 844), amount: 0.25)
        let landscape = Self.items(in: CGSize(width: 844, height: 390), amount: 0.25)
        let landscapeByCell = Dictionary(uniqueKeysWithValues: landscape.map { ("\($0.row),\($0.column)", $0) })
        var shared = 0
        for item in portrait {
            guard let other = landscapeByCell["\(item.row),\(item.column)"] else {
                continue
            }
            shared += 1
            #expect(item == other)
        }
        #expect(shared > 5)
    }

    @Test("位置はならべるときの枠から間隔の 30% まで、大きさは 0.8〜1.2 倍、傾きは ±18° の中で散らす", arguments: [0.0, 0.25, 0.5, 1.0])
    func withinRanges(amount: Double) {
        let spacing = OshiPhotoDecorationLayout.spacing(amount: amount)
        let diameter = OshiPhotoDecorationLayout.diameter(amount: amount)
        for size in Self.sizes {
            let items = Self.items(in: size, amount: amount)
            #expect(!items.isEmpty)
            for item in items {
                let center = Self.gridCenter(row: item.row, column: item.column, amount: amount)
                #expect(abs(item.rect.midX - center.x) <= spacing * 0.3 + 0.001, "\(item)")
                #expect(abs(item.rect.midY - center.y) <= spacing * 0.3 + 0.001, "\(item)")
                #expect(item.rect.width == item.rect.height)
                let scale = item.rect.width / diameter
                #expect(scale >= 0.8 - 0.0001 && scale <= 1.2 + 0.0001, "\(scale)")
                #expect(abs(item.rotation) <= 18, "\(item.rotation)")
            }
        }
    }

    @Test("位置・大きさ・傾きは枠ごとにばらつく（ならべるときと見分けがつく）")
    func varies() {
        let amount = 0.25
        let items = Self.items(in: CGSize(width: 390, height: 844), amount: amount)
        let diameter = OshiPhotoDecorationLayout.diameter(amount: amount)
        let spacing = OshiPhotoDecorationLayout.spacing(amount: amount)
        // 傾きが 5° より大きい枠が半分より多い（±18° に一様なら 7 割ほど）
        let tilted = items.filter { abs($0.rotation) > 5 }
        #expect(Double(tilted.count) > Double(items.count) * 0.5, "\(tilted.count) / \(items.count)")
        // 時計回りと反時計回りの両方がある
        #expect(items.contains { $0.rotation > 5 })
        #expect(items.contains { $0.rotation < -5 })
        // 大きさは 0.9 倍より小さい枠も 1.1 倍より大きい枠もある
        #expect(items.contains { $0.rect.width < diameter * 0.9 })
        #expect(items.contains { $0.rect.width > diameter * 1.1 })
        // 位置が間隔の 10% より動いた枠が半分より多い
        let moved = items.filter {
            let center = Self.gridCenter(row: $0.row, column: $0.column, amount: amount)
            return hypot($0.rect.midX - center.x, $0.rect.midY - center.y) > spacing * 0.1
        }
        #expect(Double(moved.count) > Double(items.count) * 0.5, "\(moved.count) / \(items.count)")
    }

    @Test("地に少しでもかかる枠だけを置き、上下左右の端の近くにも置く", arguments: sizes)
    func coversEdges(size: CGSize) {
        let ground = CGRect(origin: .zero, size: size)
        for amount in [0.0, 1.0] {
            let items = Self.items(in: size, amount: amount)
            #expect(items.allSatisfy { $0.boundingRect.intersects(ground) })
            let band = OshiPhotoDecorationLayout.spacing(amount: amount)
            #expect(items.contains { $0.rect.midX < band })
            #expect(items.contains { $0.rect.midX > size.width - band })
            #expect(items.contains { $0.rect.midY < band })
            #expect(items.contains { $0.rect.midY > size.height - band })
        }
    }

    @Test("iPhone・iPad・横向きのどれでも偏らない（地を 4 つに分けて、どこも同じくらい覆う）", arguments: sizes)
    func evenAcrossGround(size: CGSize) {
        let halfWidth = size.width / 2
        let halfHeight = size.height / 2
        let quadrants = [
            CGRect(x: 0, y: 0, width: halfWidth, height: halfHeight),
            CGRect(x: halfWidth, y: 0, width: halfWidth, height: halfHeight),
            CGRect(x: 0, y: halfHeight, width: halfWidth, height: halfHeight),
            CGRect(x: halfWidth, y: halfHeight, width: halfWidth, height: halfHeight)
        ]
        for amount in [0.25, 0.5, 1.0] {
            let whole = OshiPhotoDecorationLayoutTests.coverage(in: size, amount: amount, arrangement: .scatter)
            let parts = quadrants.map {
                OshiPhotoDecorationLayoutTests.coverage(in: size, amount: amount, arrangement: .scatter, region: $0)
            }
            for part in parts {
                #expect(abs(part - whole) <= whole * 0.35, "量 \(amount): \(parts) / \(whole)")
            }
        }
    }

    @Test("量を増やすほど地を覆う割合が増え、ならべるときと同じくらい覆う", arguments: sizes)
    func coverageGrowsWithAmount(size: CGSize) {
        let amounts = [0.0, 0.25, 0.5, 0.75, 1.0]
        let scattered = amounts.map { OshiPhotoDecorationLayoutTests.coverage(in: size, amount: $0, arrangement: .scatter) }
        for (lower, higher) in zip(scattered, scattered.dropFirst()) {
            #expect(lower < higher, "\(scattered)")
        }
        let grid = amounts.map { OshiPhotoDecorationLayoutTests.coverage(in: size, amount: $0) }
        for (scatter, aligned) in zip(scattered, grid) {
            #expect(abs(scatter - aligned) <= aligned * 0.3, "ちらす \(scattered) / ならべる \(grid)")
        }
        #expect(scattered[4] > 0.7, "\(scattered)")
    }

    @Test("ちらしても、推しが 3 人以上なら、となり合う枠（ならべるときの並び）はどれも別の推し")
    func neighborsDiffer() {
        let items = Self.items(in: CGSize(width: 600, height: 800), amount: 0.5)
        let byCell = Dictionary(uniqueKeysWithValues: items.map { ("\($0.row),\($0.column)", $0) })
        var pairs = 0
        for item in items {
            // 同じ行の右と、下の行の 2 つ（奇数の行は右にずれている）
            let below = item.row.isMultiple(of: 2) ? [item.column - 1, item.column] : [item.column, item.column + 1]
            let neighbors = [(item.row, item.column + 1)] + below.map { (item.row + 1, $0) }
            for (row, column) in neighbors {
                guard let other = byCell["\(row),\(column)"] else {
                    continue
                }
                pairs += 1
                let photo = OshiPhotoDecorationLayout.photoIndex(row: item.row, column: item.column, count: 3)
                let otherPhoto = OshiPhotoDecorationLayout.photoIndex(row: other.row, column: other.column, count: 3)
                #expect(photo != otherPhoto, "\(item) \(other)")
            }
        }
        #expect(pairs > 0)
    }
}

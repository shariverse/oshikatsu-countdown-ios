//
//  StickerPlacementTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

/// ステッカーのテストで使うファイル名と置き方。
nonisolated enum StickerPlacementFixtures {
    static let bear = "11111111-1111-1111-1111-111111111111.png"
    static let rabbit = "22222222-2222-2222-2222-222222222222.png"
    static let penlight = "33333333-3333-3333-3333-333333333333.png"

    /// `count` 枚の棚のステッカー（ファイル名は数から作る）。
    static func shelf(count: Int) -> [ShelfSticker] {
        (0..<count).map { index in
            ShelfSticker(fileName: String(format: "00000000-0000-0000-0000-%012d.png", index))
        }
    }
}

struct StickerPlacementTests {
    @Test("中心の位置は枠の中（0〜1）に収め、数でなければ真ん中にする")
    func positionIsClamped() {
        #expect(StickerPlacementRules.position(0.3) == 0.3)
        #expect(StickerPlacementRules.position(-0.2) == 0)
        #expect(StickerPlacementRules.position(1.5) == 1)
        #expect(StickerPlacementRules.position(.nan) == 0.5)
        #expect(StickerPlacementRules.position(.infinity) == 0.5)
    }

    @Test("大きさは枠の幅の 10%〜100% に収め、数でなければ既定（40%）にする")
    func sizeIsClamped() {
        #expect(StickerPlacementRules.size(0.5) == 0.5)
        #expect(StickerPlacementRules.size(0.01) == 0.1)
        #expect(StickerPlacementRules.size(3) == 1)
        #expect(StickerPlacementRules.size(.nan) == StickerPlacementRules.defaultSize)
        #expect(StickerPlacementRules.defaultSize == 0.4)
    }

    @Test("傾きは -180 以上 180 未満の度にし、数でなければ 0 にする")
    func rotationIsWrapped() {
        #expect(StickerPlacementRules.rotation(30) == 30)
        #expect(StickerPlacementRules.rotation(190) == -170)
        #expect(StickerPlacementRules.rotation(-190) == 170)
        #expect(StickerPlacementRules.rotation(180) == -180)
        #expect(StickerPlacementRules.rotation(-180) == -180)
        #expect(StickerPlacementRules.rotation(720 + 45) == 45)
        #expect(StickerPlacementRules.rotation(.nan) == 0)
        #expect(StickerPlacementRules.rotation(-.infinity) == 0)
    }

    @Test("足すステッカーは、置いている枚数ぶん右下へずらし、5 枚ごとに元の位置に戻す。予定の詳細は下のほうに置く")
    func newCenterCascades() {
        let first = StickerPlacementRules.newCenter(on: .home, existingCount: 0)
        #expect(first.x == 0.5 && first.y == 0.5)
        let third = StickerPlacementRules.newCenter(on: .home, existingCount: 2)
        #expect(abs(third.x - 0.58) < 1e-9 && abs(third.y - 0.58) < 1e-9)
        let sixth = StickerPlacementRules.newCenter(on: .home, existingCount: 5)
        #expect(sixth.x == 0.5 && sixth.y == 0.5)
        let detail = StickerPlacementRules.newCenter(on: .eventDetail, existingCount: 0)
        #expect(detail.x == 0.5 && detail.y == 0.8)
        let lastDetail = StickerPlacementRules.newCenter(on: .eventDetail, existingCount: 4)
        #expect(lastDetail.y <= 1)
    }

    @Test("置いたステッカーは、作るときも書き換えるときも範囲に収める")
    func placedStickerIsNormalized() {
        var sticker = PlacedSticker(fileName: StickerPlacementFixtures.bear, centerX: -1, centerY: 2, size: 9, rotation: 270)
        #expect(sticker.centerX == 0)
        #expect(sticker.centerY == 1)
        #expect(sticker.size == 1)
        #expect(sticker.rotation == -90)
        sticker.centerX = .nan
        sticker.size = 0
        sticker.rotation = -200
        #expect(sticker.centerX == 0.5)
        #expect(sticker.size == 0.1)
        #expect(sticker.rotation == 160)
    }

    @Test("棚のステッカーを置くと、白いふち・影はそのステッカーの既定になる")
    func placedFromShelfUsesDefaults() {
        let shelf = ShelfSticker(fileName: StickerPlacementFixtures.bear, hasOutline: false, hasShadow: true)
        let placed = PlacedSticker(sticker: shelf, centerX: 0.2, centerY: 0.7)
        #expect(placed.fileName == StickerPlacementFixtures.bear)
        #expect(!placed.hasOutline)
        #expect(placed.hasShadow)
        #expect(placed.size == StickerPlacementRules.defaultSize)
        #expect(placed.rotation == 0)
    }

    @Test("位置と大きさは、縦長の枠に対する割合から pt にする")
    func geometryInFrame() {
        let sticker = PlacedSticker(fileName: StickerPlacementFixtures.bear, centerX: 0.25, centerY: 0.5, size: 0.5)
        let frame = CGRect(x: 10, y: -20, width: 400, height: 866)
        #expect(sticker.center(in: frame) == CGPoint(x: 110, y: 413))
        #expect(sticker.side(in: frame) == 200)
    }

    @Test("傾けたステッカーを囲む範囲は、長い辺の正方形を回した範囲。すべてを囲む範囲は、それぞれの範囲を合わせたもの")
    func boundsInFrame() throws {
        let frame = CGRect(x: 0, y: 0, width: 400, height: 866)
        let straight = PlacedSticker(fileName: StickerPlacementFixtures.bear, centerX: 0.5, centerY: 0.5, size: 0.5)
        #expect(straight.bounds(in: frame) == CGRect(x: 100, y: 333, width: 200, height: 200))
        let tilted = PlacedSticker(fileName: StickerPlacementFixtures.bear, centerX: 0.25, centerY: 0.1, size: 0.25, rotation: 45)
        let rect = tilted.bounds(in: frame)
        // 一辺 100pt の正方形を 45 度回すと、囲む範囲の一辺は 100√2
        #expect(abs(rect.width - 100 * 2.0.squareRoot()) < 1e-6)
        #expect(abs(rect.midX - 100) < 1e-6 && abs(rect.midY - 86.6) < 1e-6)
        let union = try #require(PlacedSticker.bounds(of: [straight, tilted], in: frame))
        #expect(union == straight.bounds(in: frame).union(rect))
        #expect(PlacedSticker.bounds(of: [], in: frame) == nil)
    }

    @Test("書いた置き方は読み直しても同じ。読めない項目は飛ばし、範囲の外の値は収め、書いていない値は既定にする")
    func codingIsLossy() throws {
        let homeCommon = StickerPlacementTarget(screen: .home, scope: .common)
        let oshiID = try #require(UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA"))
        let detailOshi = StickerPlacementTarget(screen: .eventDetail, scope: .oshi(oshiID))
        let placements: [StickerPlacementTarget: [PlacedSticker]] = [
            homeCommon: [PlacedSticker(fileName: StickerPlacementFixtures.bear, centerX: 0.3, centerY: 0.4, size: 0.5, rotation: 12)],
            detailOshi: [PlacedSticker(fileName: StickerPlacementFixtures.rabbit, hasOutline: false, hasShadow: false)]
        ]
        let data = try #require(StickerSettingsCoding.data(placements: placements))
        #expect(StickerSettingsCoding.placements(from: data) == placements)
        // 同じ置き方なら同じデータになる
        #expect(StickerSettingsCoding.data(placements: placements) == data)

        let id = UUID().uuidString
        let broken = Data("""
        [
          {"screen": "home", "stickers": [
            {"id": "\(id)", "fileName": "\(StickerPlacementFixtures.bear)", "centerX": 9, "size": "big"},
            {"fileName": "\(StickerPlacementFixtures.rabbit)"}
          ]},
          {"screen": "lockScreen", "stickers": []},
          "壊れた項目"
        ]
        """.utf8)
        let read = StickerSettingsCoding.placements(from: broken)
        let stickers = try #require(read[homeCommon])
        #expect(read.count == 1)
        #expect(stickers.count == 1)
        #expect(stickers[0].centerX == 1)
        #expect(stickers[0].centerY == 0.5)
        #expect(stickers[0].size == StickerPlacementRules.defaultSize)
        #expect(stickers[0].hasOutline && stickers[0].hasShadow)
        #expect(StickerSettingsCoding.placements(from: Data("{}".utf8)).isEmpty)
        #expect(StickerSettingsCoding.placements(from: nil).isEmpty)
        #expect(StickerSettingsCoding.data(placements: [homeCommon: []]) == nil)
    }

    @Test("棚は読めない項目を飛ばして読む。空なら書かない")
    func shelfCoding() throws {
        let shelf = [ShelfSticker(fileName: StickerPlacementFixtures.bear, hasOutline: false, hasShadow: true)]
        let data = try #require(StickerSettingsCoding.data(shelf: shelf))
        #expect(StickerSettingsCoding.shelf(from: data) == shelf)
        let broken = Data("""
        [{"fileName": "\(StickerPlacementFixtures.rabbit)", "hasOutline": true, "hasShadow": false}, {"fileName": 3}]
        """.utf8)
        #expect(StickerSettingsCoding.shelf(from: broken) == [ShelfSticker(fileName: StickerPlacementFixtures.rabbit, hasShadow: false)])
        #expect(StickerSettingsCoding.shelf(from: Data("not json".utf8)).isEmpty)
        #expect(StickerSettingsCoding.data(shelf: []) == nil)
    }
}

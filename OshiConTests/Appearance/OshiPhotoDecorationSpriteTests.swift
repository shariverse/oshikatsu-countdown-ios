//
//  OshiPhotoDecorationSpriteTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

/// 飾りの写真を形の画像にする規則（`OshiPhotoDecorationSprite`）。画素は左上が原点。
struct OshiPhotoDecorationSpriteTests {
    private typealias Pixels = OshiPhotoDecorationTests.RGBAPixels

    /// 赤い写真を一辺 100 画素の形の画像にして、画素を読む。缶バッジの輪とチェキのハートは青。
    private static func pixels(of shape: OshiPhotoDecorationShape) throws -> Pixels {
        let photo = try #require(OshiPhotoDecorationTests.solidImage(width: 300, height: 200, red: 255))
        let tint = OshiPhotoDecorationSprite.Tint(ring: RGBColor(red: 0, green: 0, blue: 1), heart: RGBColor(red: 0, green: 0, blue: 1))
        let image = try #require(OshiPhotoDecorationSprite.image(from: photo, shape: shape, pixelLength: 100, tint: tint))
        #expect(image.width == 100)
        #expect(image.height == 100)
        return try #require(OshiPhotoDecorationTests.rgbaPixels(of: image))
    }

    private static func isPhoto(_ pixels: Pixels, x: Int, y: Int) -> Bool {
        pixels.alpha(x: x, y: y) == 255 && pixels.red(x: x, y: y) > 240 && pixels.blue(x: x, y: y) < 15
    }

    private static func isTint(_ pixels: Pixels, x: Int, y: Int) -> Bool {
        pixels.alpha(x: x, y: y) == 255 && pixels.blue(x: x, y: y) > 240 && pixels.red(x: x, y: y) < 15
    }

    private static func isWhite(_ pixels: Pixels, x: Int, y: Int) -> Bool {
        let channels = [pixels.red(x: x, y: y), pixels.green(x: x, y: y), pixels.blue(x: x, y: y)]
        return pixels.alpha(x: x, y: y) == 255 && channels.allSatisfy { $0 > 240 }
    }

    @Test("丸: 丸の外は透明、中は写真の色")
    func circle() throws {
        let pixels = try Self.pixels(of: .circle)
        #expect(pixels.alpha(x: 0, y: 0) == 0)
        #expect(pixels.alpha(x: 99, y: 99) == 0)
        #expect(Self.isPhoto(pixels, x: 50, y: 50))
        #expect(Self.isPhoto(pixels, x: 50, y: 3))
    }

    @Test("ハート: 2 つの山の間のくぼみと下の角の外は透明、山と中は写真の色")
    func heart() throws {
        let pixels = try Self.pixels(of: .heart)
        #expect(pixels.alpha(x: 50, y: 6) == 0)
        #expect(pixels.alpha(x: 8, y: 90) == 0)
        #expect(pixels.alpha(x: 92, y: 90) == 0)
        #expect(Self.isPhoto(pixels, x: 50, y: 50))
        #expect(Self.isPhoto(pixels, x: 30, y: 12))
        #expect(Self.isPhoto(pixels, x: 70, y: 12))
        #expect(Self.isPhoto(pixels, x: 50, y: 90))
    }

    @Test("星: 上の角とまん中は写真の色、下の 2 本の足の間と角の外は透明")
    func star() throws {
        let pixels = try Self.pixels(of: .star)
        #expect(Self.isPhoto(pixels, x: 50, y: 55))
        #expect(Self.isPhoto(pixels, x: 50, y: 8))
        #expect(pixels.alpha(x: 50, y: 92) == 0)
        #expect(pixels.alpha(x: 5, y: 5) == 0)
        #expect(pixels.alpha(x: 95, y: 5) == 0)
        #expect(pixels.alpha(x: 15, y: 70) == 0)
    }

    @Test("缶バッジ: 丸い写真を推し色の輪で縁取り、影は下に落ちる。左上にツヤ")
    func canBadge() throws {
        let pixels = try Self.pixels(of: .canBadge)
        // 枠は一辺 100 / 1.28 ≈ 78 画素で、まん中にある。輪の太さは枠の 1/16 ≈ 5 画素
        #expect(Self.isPhoto(pixels, x: 50, y: 65))
        #expect(Self.isTint(pixels, x: 50, y: 86))
        #expect(Self.isTint(pixels, x: 13, y: 50))
        // ツヤは写真の上を白く明るくする
        #expect(pixels.green(x: 40, y: 27) > 40, "\(pixels.green(x: 40, y: 27))")
        #expect(pixels.alpha(x: 0, y: 0) == 0)
        // 影は下へ落ちる（上の外より下の外のほうが濃い）
        #expect(pixels.alpha(x: 50, y: 93) > pixels.alpha(x: 50, y: 7))
        #expect(pixels.alpha(x: 50, y: 93) > 0)
    }

    @Test("チェキ: 白い枠の中に写真、下の余白の右に推し色のハート。影は下に落ちる")
    func cheki() throws {
        let pixels = try Self.pixels(of: .cheki)
        // 枠は高さ ≈ 78 画素・幅 ≈ 62 画素（84:106）で、まん中にある
        #expect(Self.isWhite(pixels, x: 50, y: 13))
        #expect(Self.isWhite(pixels, x: 30, y: 83))
        #expect(Self.isPhoto(pixels, x: 50, y: 45))
        #expect(Self.isTint(pixels, x: 73, y: 83))
        #expect(pixels.alpha(x: 2, y: 50) == 0)
        #expect(pixels.alpha(x: 98, y: 50) == 0)
        #expect(pixels.alpha(x: 50, y: 95) > pixels.alpha(x: 50, y: 5))
    }

    @Test("影のある形（缶バッジ・チェキ）だけ、影の分だけ画像を枠より広げる")
    func marginAndDrawingRect() {
        let slot = CGRect(x: 10, y: 20, width: 50, height: 50)
        for shape in [OshiPhotoDecorationShape.circle, .heart, .star] {
            #expect(OshiPhotoDecorationSprite.margin(of: shape) == 0)
            #expect(OshiPhotoDecorationSprite.drawingRect(for: slot, shape: shape) == slot)
            #expect(OshiPhotoDecorationSprite.pixelLength(of: shape, displayScale: 3) == 231)
            #expect(!OshiPhotoDecorationSprite.usesTint(shape))
        }
        for shape in [OshiPhotoDecorationShape.canBadge, .cheki] {
            #expect(OshiPhotoDecorationSprite.margin(of: shape) == 0.14)
            let rect = OshiPhotoDecorationSprite.drawingRect(for: slot, shape: shape)
            #expect(rect.midX == slot.midX)
            #expect(rect.midY == slot.midY)
            #expect(abs(rect.width - 64) < 0.001)
            #expect(OshiPhotoDecorationSprite.pixelLength(of: shape, displayScale: 3) == 296)
            #expect(OshiPhotoDecorationSprite.usesTint(shape))
        }
    }

    @Test("チェキだけ縦長（幅は高さの 84/106）で、ほかの形は枠いっぱい")
    func contentSize() {
        for shape in OshiPhotoDecorationShape.allCases where shape != .cheki {
            #expect(OshiPhotoDecorationSprite.contentSize(of: shape, slotLength: 106) == CGSize(width: 106, height: 106))
        }
        #expect(OshiPhotoDecorationSprite.contentSize(of: .cheki, slotLength: 106) == CGSize(width: 84, height: 106))
    }

    @Test("ハートと星は枠に収まり、まん中に置く")
    func pathsFitInRect() {
        let rect = CGRect(x: 10, y: 20, width: 100, height: 100)
        let heart = OshiPhotoDecorationSprite.heartPath(in: rect).boundingBoxOfPath
        let star = OshiPhotoDecorationSprite.starPath(in: rect).boundingBoxOfPath
        for box in [heart, star] {
            #expect(rect.insetBy(dx: -0.01, dy: -0.01).contains(box), "\(box)")
            #expect(abs(box.midX - rect.midX) < 0.01, "\(box)")
            #expect(abs(box.midY - rect.midY) < 0.5, "\(box)")
            // 幅か高さのどちらかは枠いっぱい
            #expect(max(box.width, box.height) > 99, "\(box)")
        }
    }

    @Test("作れない大きさ・写真なら nil。1 色の画像は指定の一辺と色")
    func invalidAndSolid() throws {
        let photo = try #require(OshiPhotoDecorationTests.solidImage(width: 10, height: 10, red: 255))
        #expect(OshiPhotoDecorationSprite.image(from: photo, shape: .circle, pixelLength: 0) == nil)
        #expect(OshiPhotoDecorationSprite.solidImage(color: .white, pixelLength: 0) == nil)
        let solid = try #require(OshiPhotoDecorationSprite.solidImage(color: RGBColor(red: 0, green: 0, blue: 1), pixelLength: 12))
        #expect(solid.width == 12)
        let pixels = try #require(OshiPhotoDecorationTests.rgbaPixels(of: solid))
        #expect(Self.isTint(pixels, x: 6, y: 6))
    }
}

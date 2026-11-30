//
//  StickerMaskTests.swift
//  OshiConTests
//

import CoreGraphics
import CoreVideo
import Foundation
@testable import OshiCon
import Testing

struct StickerMaskTests {
    @Test("画素の数が幅 × 高さと合わなければ作らない")
    func rejectsMismatchedCount() {
        #expect(StickerMask(width: 2, height: 2, alpha: [0, 0, 0]) == nil)
        #expect(StickerMask(width: 0, height: 2, alpha: []) == nil)
        #expect(StickerMask(width: 2, height: 1, alpha: [0, 255])?.alpha == [0, 255])
    }

    @Test("範囲の外の画素は読めば 0 で、書いても変わらない")
    func outOfRange() {
        var mask = StickerMask(width: 3, height: 2, fill: 9)
        mask[3, 0] = 200
        mask[-1, 1] = 200
        mask[0, 2] = 200
        #expect(mask.alpha == [UInt8](repeating: 9, count: 6))
        #expect(mask[5, 5] == 0)
        mask[2, 1] = 200
        #expect(mask.alpha.last == 200)
    }

    @Test("不透明な範囲は、しきい値以上の画素を囲む最小の範囲（薄いにじみは数えない）")
    func bounds() {
        var mask = StickerFixtures.mask(width: 20, height: 10, opaque: StickerPixelBounds(minX: 4, minY: 2, maxX: 9, maxY: 7))
        mask[0, 0] = 7
        mask[19, 9] = 3
        #expect(mask.bounds(threshold: 8) == StickerPixelBounds(minX: 4, minY: 2, maxX: 9, maxY: 7))
        #expect(mask.bounds(threshold: 1) == StickerPixelBounds(minX: 0, minY: 0, maxX: 20, maxY: 10))
        #expect(StickerMask(width: 5, height: 5).bounds(threshold: 1) == nil)
    }

    @Test("合わせると、画素ごとに大きいほうの不透明度になる。大きさが違えば合わせない")
    func union() throws {
        let first = try #require(StickerMask(width: 3, height: 1, alpha: [10, 200, 0]))
        let second = try #require(StickerMask(width: 3, height: 1, alpha: [50, 100, 0]))
        #expect(first.union(second)?.alpha == [50, 200, 0])
        #expect(first.union(StickerMask(width: 1, height: 3)) == nil)
    }

    @Test("グレースケールの画像にすると、白が被写体・黒が透明になる")
    func grayscaleImage() throws {
        let mask = try #require(StickerMask(width: 2, height: 2, alpha: [0, 64, 128, 255]))
        let image = try #require(mask.grayscaleImage())
        #expect(image.width == 2)
        #expect(image.height == 2)
        #expect(image.colorSpace?.model == .monochrome)
        var read = [UInt8](repeating: 0, count: 4)
        read.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress,
                width: 2,
                height: 2,
                bitsPerComponent: 8,
                bytesPerRow: 2,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            )
            context?.draw(image, in: CGRect(x: 0, y: 0, width: 2, height: 2))
        }
        #expect(read == [0, 64, 128, 255])
    }

    @Test("Vision の 32 bit の浮動小数点のマスクを 0〜255 にする（範囲の外は端に寄せ、行の余りの画素は読まない）")
    func floatPixelBuffer() throws {
        let values: [Float] = [0, 0.5, 1, 1.5, -1, .nan]
        let buffer = try #require(Self.pixelBuffer(width: 3, height: 2, format: kCVPixelFormatType_OneComponent32Float) { row, column in
            values[row * 3 + column]
        })
        let mask = try #require(StickerMask(pixelBuffer: buffer))
        #expect(mask.width == 3)
        #expect(mask.height == 2)
        #expect(mask.alpha == [0, 128, 255, 255, 0, 0])
    }

    @Test("8 bit のマスクはそのまま読む。ほかの形式は読まない")
    func otherPixelBuffers() throws {
        let gray = try #require(Self.pixelBuffer(width: 2, height: 2, format: kCVPixelFormatType_OneComponent8) { row, column in
            UInt8(row * 100 + column * 10)
        })
        #expect(StickerMask(pixelBuffer: gray)?.alpha == [0, 10, 100, 110])
        let color = try #require(Self.pixelBuffer(width: 2, height: 2, format: kCVPixelFormatType_32BGRA) { _, _ in UInt32(0) })
        #expect(StickerMask(pixelBuffer: color) == nil)
    }

    /// 1 画素の値を `value(row, column)` で埋めた画素のバッファ。
    private static func pixelBuffer<Value>(
        width: Int,
        height: Int,
        format: OSType,
        value: (Int, Int) -> Value
    ) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        guard CVPixelBufferCreate(nil, width, height, format, nil, &buffer) == kCVReturnSuccess, let buffer else {
            return nil
        }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer {
            CVPixelBufferUnlockBaseAddress(buffer, [])
        }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else {
            return nil
        }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        for row in 0..<height {
            let rowStart = base.advanced(by: row * bytesPerRow).assumingMemoryBound(to: Value.self)
            for column in 0..<width {
                rowStart[column] = value(row, column)
            }
        }
        return buffer
    }
}

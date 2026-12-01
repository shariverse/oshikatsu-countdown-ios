//
//  StickerFixtures.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon

/// ステッカーのテストで使う画像とマスク。
nonisolated enum StickerFixtures {
    /// 背景の色（灰色）。
    static let background: [UInt8] = [128, 128, 128]
    /// 被写体の色（赤）。
    static let subject: [UInt8] = [220, 20, 60]

    /// 幅 `width`・高さ `height` の画像。背景は灰色、`subjectRect`（左上が原点の画素の範囲）を赤で塗る。
    static func image(width: Int, height: Int, subjectRect: CGRect? = nil) -> CGImage {
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else {
            preconditionFailure("画像を作れない")
        }
        context.setFillColor(color(background))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        if let subjectRect {
            // CGContext は y が上向きなので、左上が原点の範囲を上下に反転して塗る
            context.setFillColor(color(subject))
            context.fill(subjectRect.offsetBy(dx: 0, dy: CGFloat(height) - subjectRect.maxY - subjectRect.minY))
        }
        guard let image = context.makeImage() else {
            preconditionFailure("画像を作れない")
        }
        return image
    }

    /// 幅 `width`・高さ `height` の透明の画像。`subjectRect`（左上が原点の画素の範囲）を、不透明度 `alpha` の赤で塗る（同梱のステッカーの絵の代わり）。
    static func transparentImage(width: Int, height: Int, subjectRect: CGRect? = nil, alpha: UInt8 = 255) -> CGImage {
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            preconditionFailure("画像を作れない")
        }
        context.clear(CGRect(x: 0, y: 0, width: width, height: height))
        if let subjectRect {
            context.setFillColor(color(subject).copy(alpha: CGFloat(alpha) / 255) ?? color(subject))
            context.fill(subjectRect.offsetBy(dx: 0, dy: CGFloat(height) - subjectRect.maxY - subjectRect.minY))
        }
        guard let image = context.makeImage() else {
            preconditionFailure("画像を作れない")
        }
        return image
    }

    /// `rect`（左上が原点の画素の範囲）を `level`、ほかを 0 にしたマスク。
    static func mask(width: Int, height: Int, opaque rect: StickerPixelBounds, level: UInt8 = 255) -> StickerMask {
        var mask = StickerMask(width: width, height: height)
        for row in rect.minY..<rect.maxY {
            for column in rect.minX..<rect.maxX {
                mask[column, row] = level
            }
        }
        return mask
    }

    /// 画像の画素（sRGB・乗算済みアルファの RGBA）。
    static func pixels(of image: CGImage) -> RGBAPixels {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        bytes.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: image.width,
                height: image.height,
                bitsPerComponent: 8,
                bytesPerRow: image.width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                preconditionFailure("画像を読めない")
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return RGBAPixels(width: image.width, height: image.height, bytes: bytes)
    }

    /// 画像の画素（左上が原点）。
    struct RGBAPixels {
        let width: Int
        let height: Int
        let bytes: [UInt8]

        /// 画素 (x, y) の RGBA（乗算済み）。
        func rgba(x: Int, y: Int) -> [UInt8] {
            let index = (y * width + x) * 4
            return Array(bytes[index..<(index + 4)])
        }

        /// 画素 (x, y) の不透明度。
        func alpha(x: Int, y: Int) -> UInt8 {
            bytes[(y * width + x) * 4 + 3]
        }

        /// 画素 (x, y) が、不透明な `rgb` の色か（誤差 `tolerance` まで）。
        func isOpaque(x: Int, y: Int, _ rgb: [UInt8], tolerance: Int = 6) -> Bool {
            let pixel = rgba(x: x, y: y)
            return pixel[3] == 255 && (0..<3).allSatisfy { abs(Int(pixel[$0]) - Int(rgb[$0])) <= tolerance }
        }
    }

    /// sRGB の色（画像と同じ色空間で塗り、画素の値が `rgb` のままになるように）。
    private static func color(_ rgb: [UInt8]) -> CGColor {
        let srgb = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let components = rgb.map { CGFloat($0) / 255 } + [1]
        guard let color = CGColor(colorSpace: srgb, components: components) else {
            preconditionFailure("色を作れない")
        }
        return color
    }
}

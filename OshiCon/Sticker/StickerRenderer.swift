//
//  StickerRenderer.swift
//  OshiCon
//

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// 書き出したステッカー。透過の画像と、その PNG。
nonisolated struct StickerExport: Sendable {
    let image: CGImage
    let pngData: Data
}

/// 作業用の画像を、手直しした不透明度（`StickerMask`）で切り抜き、透過の PNG のステッカーにする。
///
/// 範囲と大きさは `StickerExportLayout`（被写体の周りに余白を付けて切り詰め、長い辺を上限まで縮める）。白いふちは `StickerOutlineMask`。
/// 色空間は写真のもの（HDR は Display P3 に落とす。`PhotoResizer.outputColorSpaces(for:)`）、メタデータ（位置情報など）は付けない。
nonisolated enum StickerRenderer {
    /// 被写体の範囲に数える不透明度（約 3%）。Vision のマスクのごく薄いにじみで範囲が広がらないようにする。
    static let boundsThreshold: UInt8 = 8

    /// 書き出す。被写体の画素が無い（`boundsThreshold` 以上の画素が無い）・大きさが合わない・描けなければ nil。
    /// 重いので、メインアクターの外で行う。
    @concurrent
    static func export(image: CGImage, mask: StickerMask, options: StickerExportOptions = StickerExportOptions()) async -> StickerExport? {
        guard let rendered = render(image: image, mask: mask, options: options),
              let pngData = pngData(from: rendered) else {
            return nil
        }
        return StickerExport(image: rendered, pngData: pngData)
    }

    /// 透過の画像に描く。被写体の画素が無い・大きさが合わない・描けなければ nil。
    static func render(image: CGImage, mask: StickerMask, options: StickerExportOptions = StickerExportOptions()) -> CGImage? {
        guard mask.width == image.width, mask.height == image.height,
              let subjectBounds = mask.bounds(threshold: boundsThreshold) else {
            return nil
        }
        let layout = StickerExportLayout(subjectBounds: subjectBounds, options: options)
        let imageRect = layout.imageRect(imageWidth: image.width, imageHeight: image.height)
        guard let alpha = scaledAlpha(of: mask, layout: layout, imageRect: imageRect) else {
            return nil
        }
        let outline = layout.outlineWidth > 0
            ? StickerOutlineMask.levels(
                alpha: alpha,
                width: layout.outputWidth,
                height: layout.outputHeight,
                outlineWidth: layout.outlineWidth
            )
            : nil
        return composite(image: image, alpha: alpha, outline: outline, layout: layout, imageRect: imageRect)
    }

    /// 不透明度を、書き出す画像の範囲と大きさに描き直したもの（左上から行ごと）。
    private static func scaledAlpha(of mask: StickerMask, layout: StickerExportLayout, imageRect: CGRect) -> [UInt8]? {
        guard let maskImage = mask.grayscaleImage() else {
            return nil
        }
        var alpha = [UInt8](repeating: 0, count: layout.outputWidth * layout.outputHeight)
        let drawn = alpha.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: layout.outputWidth,
                height: layout.outputHeight,
                bitsPerComponent: 8,
                bytesPerRow: layout.outputWidth,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else {
                return false
            }
            context.interpolationQuality = .high
            context.draw(maskImage, in: imageRect)
            return true
        }
        return drawn ? alpha : nil
    }

    /// 写真を描き、不透明度を掛け、白いふち（`outline`）を後ろに敷いた画像。
    private static func composite(
        image: CGImage,
        alpha: [UInt8],
        outline: [UInt8]?,
        layout: StickerExportLayout,
        imageRect: CGRect
    ) -> CGImage? {
        let width = layout.outputWidth
        let height = layout.outputHeight
        for space in PhotoResizer.outputColorSpaces(for: image.colorSpace) {
            guard let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ), let data = context.data else {
                continue
            }
            context.clear(CGRect(x: 0, y: 0, width: width, height: height))
            context.interpolationQuality = .high
            context.draw(image, in: imageRect)
            let pixels = data.bindMemory(to: UInt8.self, capacity: width * height * 4)
            applyAlpha(alpha, outline: outline, to: pixels, count: width * height)
            return context.makeImage()
        }
        return nil
    }

    /// 乗算済みアルファの画素（RGBA）に不透明度を掛け、白いふちを後ろに重ねる（ふちの上に写真を source-over で置く）。
    private static func applyAlpha(_ alpha: [UInt8], outline: [UInt8]?, to pixels: UnsafeMutablePointer<UInt8>, count: Int) {
        for index in 0..<count {
            let level = UInt32(alpha[index])
            let base = index * 4
            for channel in 0..<4 {
                pixels[base + channel] = UInt8((UInt32(pixels[base + channel]) * level + 127) / 255)
            }
            if let outline {
                addWhite(outline[index], under: pixels, at: base)
            }
        }
    }

    /// 白（乗算済みで (o, o, o, o)）を、乗算済みアルファの画素 `base` の後ろに敷く: 結果 = 画素 + 白 × (1 − 画素の不透明度)。
    private static func addWhite(_ level: UInt8, under pixels: UnsafeMutablePointer<UInt8>, at base: Int) {
        let white = (UInt32(level) * (255 - UInt32(pixels[base + 3])) + 127) / 255
        for channel in 0..<4 {
            pixels[base + channel] = UInt8(min(UInt32(pixels[base + channel]) + white, 255))
        }
    }

    /// 棚のステッカー（`StickerExportOptions.shelf` で書き出した、ふちの余白のある透過の画像）に、同じ大きさのまま白いふちを付ける。
    /// ふちの太さは、画像の中の被写体の範囲の長い辺に `outline` の割合を掛けたもの（書き出しで付けるふちと同じ）。
    /// 縮めて読んだ画像にも使える。被写体の画素が無い・描けなければ nil。重いので、メインアクターの外で呼ぶ。
    static func outlined(_ image: CGImage, outline: StickerOutline = .standard) -> CGImage? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else {
            return nil
        }
        for space in PhotoResizer.outputColorSpaces(for: image.colorSpace) {
            guard let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ), let data = context.data else {
                continue
            }
            context.clear(CGRect(x: 0, y: 0, width: width, height: height))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            let count = width * height
            let pixels = data.bindMemory(to: UInt8.self, capacity: count * 4)
            // 行の並びは CGContext の data と同じ（左上から）なので、そのまま不透明度の並びにする
            let alpha = (0..<count).map { pixels[$0 * 4 + 3] }
            guard let mask = StickerMask(width: width, height: height, alpha: alpha),
                  let bounds = mask.bounds(threshold: boundsThreshold) else {
                return nil
            }
            let outlineWidth = CGFloat(max(bounds.width, bounds.height)) * StickerExportLayout.ratio(outline.widthRatio)
            let levels = StickerOutlineMask.levels(alpha: alpha, width: width, height: height, outlineWidth: outlineWidth)
            for index in 0..<count {
                addWhite(levels[index], under: pixels, at: index * 4)
            }
            return context.makeImage()
        }
        return nil
    }

    /// 透過の画像（同梱のステッカーの絵など、写真から切り抜いていないもの）を、画像の不透明度を被写体として、
    /// 棚のステッカーと同じ形（`StickerExportOptions.shelf`。被写体の周りの余白・白いふちのぶんの余白・長い辺 1024px）に描き直す。
    /// 不透明度は画像のものをそのまま使う（`render(image:mask:options:)` のようにマスクと掛け合わせないので、なめらかな端が細らない）。
    /// 被写体の画素が無い・描けなければ nil。重いので、メインアクターの外で呼ぶ。
    static func shelfImage(fromTransparent image: CGImage) -> CGImage? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0,
              let alpha = alphaLevels(of: image),
              let mask = StickerMask(width: width, height: height, alpha: alpha),
              let subjectBounds = mask.bounds(threshold: boundsThreshold) else {
            return nil
        }
        let layout = StickerExportLayout(subjectBounds: subjectBounds, options: .shelf)
        let imageRect = layout.imageRect(imageWidth: width, imageHeight: height)
        for space in PhotoResizer.outputColorSpaces(for: image.colorSpace) {
            guard let context = CGContext(
                data: nil,
                width: layout.outputWidth,
                height: layout.outputHeight,
                bitsPerComponent: 8,
                bytesPerRow: layout.outputWidth * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                continue
            }
            context.interpolationQuality = .high
            context.clear(CGRect(x: 0, y: 0, width: layout.outputWidth, height: layout.outputHeight))
            context.draw(image, in: imageRect)
            return context.makeImage()
        }
        return nil
    }

    /// 画像の不透明度（左上から行ごと）。描けなければ nil。
    private static func alphaLevels(of image: CGImage) -> [UInt8]? {
        let width = image.width
        let height = image.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: width * 4,
                  space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ),
              let data = context.data else {
            return nil
        }
        context.clear(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let count = width * height
        let pixels = data.bindMemory(to: UInt8.self, capacity: count * 4)
        // 行の並びは CGContext の data と同じ（左上から）
        return (0..<count).map { pixels[$0 * 4 + 3] }
    }

    /// 透過の PNG にする（メタデータは付けない）。書き出せなければ nil。
    static func pngData(from image: CGImage) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }
        return output as Data
    }
}

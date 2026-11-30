//
//  StickerMask.swift
//  OshiCon
//

import CoreGraphics
import CoreVideo
import Foundation

/// ステッカーの切り抜きのマスク。画素ごとの不透明度（0 は透明、255 は被写体）を、左上の画素から行ごとに並べて持つ。
///
/// 大きさは切り抜く写真（向きを反映して縮めた作業用の画像。`StickerSource`）と同じ。座標は画素で、x は右、y は下に向かう。
/// 画素 (x, y) は、座標の範囲 [x, x + 1) × [y, y + 1) を受け持つ（中心は (x + 0.5, y + 0.5)）。
nonisolated struct StickerMask: Equatable, Sendable {
    let width: Int
    let height: Int
    /// 画素ごとの不透明度（`width × height` 個）。
    private(set) var alpha: [UInt8]

    /// すべての画素が `fill` のマスク。幅・高さは 1 以上にする。
    init(width: Int, height: Int, fill: UInt8 = 0) {
        self.width = max(width, 1)
        self.height = max(height, 1)
        alpha = [UInt8](repeating: fill, count: self.width * self.height)
    }

    /// 画素の不透明度の並びから作る。数が `width × height` と合わなければ nil。
    init?(width: Int, height: Int, alpha: [UInt8]) {
        guard width > 0, height > 0, alpha.count == width * height else {
            return nil
        }
        self.width = width
        self.height = height
        self.alpha = alpha
    }

    /// 画素 (x, y) の不透明度。範囲の外は読めば 0、書いても何もしない。
    subscript(x: Int, y: Int) -> UInt8 {
        get {
            contains(x: x, y: y) ? alpha[y * width + x] : 0
        }
        set {
            guard contains(x: x, y: y) else {
                return
            }
            alpha[y * width + x] = newValue
        }
    }

    /// 画素 (x, y) がマスクの中か。
    func contains(x: Int, y: Int) -> Bool {
        (0..<width).contains(x) && (0..<height).contains(y)
    }

    /// 不透明度が `threshold` 以上の画素を囲む最小の範囲。そのような画素が無ければ nil。
    func bounds(threshold: UInt8) -> StickerPixelBounds? {
        var minX = width
        var minY = height
        var maxX = -1
        var maxY = -1
        alpha.withUnsafeBufferPointer { buffer in
            for row in 0..<height {
                let start = row * width
                guard let first = (0..<width).first(where: { buffer[start + $0] >= threshold }),
                      let last = (0..<width).last(where: { buffer[start + $0] >= threshold }) else {
                    continue
                }
                minX = min(minX, first)
                maxX = max(maxX, last)
                minY = min(minY, row)
                maxY = row
            }
        }
        guard maxX >= 0 else {
            return nil
        }
        return StickerPixelBounds(minX: minX, minY: minY, maxX: maxX + 1, maxY: maxY + 1)
    }

    /// 画素ごとに大きいほうの不透明度を取ったマスク（被写体を合わせる）。大きさが違えば nil。
    func union(_ other: Self) -> Self? {
        guard other.width == width, other.height == height else {
            return nil
        }
        var merged = self
        merged.alpha.withUnsafeMutableBufferPointer { target in
            other.alpha.withUnsafeBufferPointer { source in
                for index in target.indices where source[index] > target[index] {
                    target[index] = source[index]
                }
            }
        }
        return merged
    }

    /// 画素の不透明度を、並び（`width × height` 個。左上から行ごと）のまま書き換える。数は変えられない。
    mutating func withUnsafeMutableAlpha<Result>(_ body: (inout UnsafeMutableBufferPointer<UInt8>) throws -> Result) rethrows -> Result {
        try alpha.withUnsafeMutableBufferPointer(body)
    }

    /// 白が被写体・黒が透明のグレースケールの画像（DeviceGray・8 bit・アルファなし）。描き先でマスクとして使う。
    func grayscaleImage() -> CGImage? {
        guard let provider = CGDataProvider(data: Data(alpha) as CFData) else {
            return nil
        }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }
}

// MARK: - Vision のマスク

nonisolated extension StickerMask {
    /// Vision が返す 1 成分の画素のバッファ（32 bit の浮動小数点 0〜1、または 8 bit）から作る。ほかの形式や読めなければ nil。
    init?(pixelBuffer: CVPixelBuffer) {
        let format = CVPixelBufferGetPixelFormatType(pixelBuffer)
        guard format == kCVPixelFormatType_OneComponent32Float || format == kCVPixelFormatType_OneComponent8 else {
            return nil
        }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        guard width > 0, height > 0,
              CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else {
            return nil
        }
        defer {
            CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)
        }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return nil
        }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        var alpha = [UInt8](repeating: 0, count: width * height)
        alpha.withUnsafeMutableBufferPointer { target in
            for row in 0..<height {
                let rowStart = base.advanced(by: row * bytesPerRow)
                if format == kCVPixelFormatType_OneComponent8 {
                    let source = rowStart.assumingMemoryBound(to: UInt8.self)
                    for column in 0..<width {
                        target[row * width + column] = source[column]
                    }
                } else {
                    let source = rowStart.assumingMemoryBound(to: Float.self)
                    for column in 0..<width {
                        target[row * width + column] = Self.level(source[column])
                    }
                }
            }
        }
        self.init(width: width, height: height, alpha: alpha)
    }

    /// 0〜1 の値を 0〜255 にする（範囲の外は端に寄せ、NaN は 0）。
    static func level(_ value: Float) -> UInt8 {
        guard value.isFinite else {
            return 0
        }
        return UInt8((min(max(value, 0), 1) * 255).rounded())
    }
}

/// 画素の範囲（左上が原点。`maxX`・`maxY` は含まない）。
nonisolated struct StickerPixelBounds: Equatable, Sendable {
    var minX: Int
    var minY: Int
    var maxX: Int
    var maxY: Int

    var width: Int {
        maxX - minX
    }

    var height: Int {
        maxY - minY
    }

    /// 両方を囲む範囲。
    func union(_ other: Self) -> Self {
        Self(minX: min(minX, other.minX), minY: min(minY, other.minY), maxX: max(maxX, other.maxX), maxY: max(maxY, other.maxY))
    }

    /// 座標の矩形（左上が原点）。
    var rect: CGRect {
        CGRect(x: minX, y: minY, width: width, height: height)
    }
}

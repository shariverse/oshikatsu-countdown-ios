//
//  StickerExportLayout.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// ステッカーを書き出すときの決まり。
nonisolated struct StickerExportOptions: Equatable, Sendable {
    /// 書き出すステッカーの長い辺の上限（画素）の既定。背景の上に置き、画面の幅の半分ほど（iPhone で約 600px）に広げても粗くならない大きさで、
    /// 何枚も置いてもメモリを食いすぎない大きさ（デコードして 1 枚 約 4MB）。
    static let defaultMaxPixelLength = 1_024
    /// 被写体の周りに付ける余白（被写体の範囲の長い辺に対する割合）の既定。
    static let defaultPaddingRatio: CGFloat = 0.04

    /// 長い辺の上限（画素）。被写体が小さければ拡大しない。
    var maxPixelLength: Int = defaultMaxPixelLength
    /// 被写体の周りに付ける余白（被写体の範囲の長い辺に対する割合）。白いふちを付けるときは、ふちの外にこの余白を付ける。
    var paddingRatio: CGFloat = defaultPaddingRatio
    /// 被写体の周りの白いふち。nil なら付けない。
    var outline: StickerOutline?
    /// 描かずに、余白だけ空けておく白いふち（描くときに `StickerRenderer.outlined(_:outline:)` で付ける）。
    /// `outline` と両方あれば、太いほうの余白を空ける。
    var outlineSpace: StickerOutline?

    /// 棚に保存するステッカー。白いふちは付けず、描くときに付けられるよう、ふちのぶんの余白を空けておく
    /// （ふちの ON/OFF で大きさが変わらない）。
    static let shelf = Self(outlineSpace: .standard)
}

/// ステッカーらしい白いふち。
nonisolated struct StickerOutline: Equatable, Sendable {
    /// 太さの既定（被写体の範囲の長い辺の 3%。長い辺 1024px のステッカーで約 30px）。
    static let standard = Self(widthRatio: 0.03)

    /// ふちの太さ（被写体の範囲の長い辺に対する割合）。
    var widthRatio: CGFloat
}

/// 書き出すステッカーの範囲と大きさ。
///
/// 被写体の範囲（不透明度が `StickerRenderer.boundsThreshold` 以上の画素を囲む範囲）の周りに、余白と白いふちのぶんを足して切り詰め、
/// 長い辺が `maxPixelLength` を超えれば縦横比のまま縮める。余白とふちは写真の外にはみ出してよい（はみ出したところは透明）。
nonisolated struct StickerExportLayout: Equatable, Sendable {
    /// 切り詰める範囲（作業用の画像の座標。左上が原点。整数の画素にそろえる）。
    let cropRect: CGRect
    /// 書き出す画像の幅（画素）。
    let outputWidth: Int
    /// 書き出す画像の高さ（画素）。
    let outputHeight: Int
    /// 書き出す画像の画素 ÷ 作業用の画像の画素（1 以下）。
    let scale: CGFloat
    /// 白いふちの太さ（書き出す画像の画素）。ふちを付けなければ 0。
    let outlineWidth: CGFloat

    init(subjectBounds: StickerPixelBounds, options: StickerExportOptions) {
        let longSide = CGFloat(max(subjectBounds.width, subjectBounds.height))
        let outlineRatio = Self.ratio(options.outline?.widthRatio ?? 0)
        let spaceRatio = max(outlineRatio, Self.ratio(options.outlineSpace?.widthRatio ?? 0))
        let paddingRatio = Self.ratio(options.paddingRatio)
        // 余白は整数の画素に丸め（割合の掛け算の誤差で 1 画素増えないよう、切り上げでなく四捨五入）、
        // ふちの太さ + 1 画素以上にして、ふちのなめらかな端が切れないようにする
        let margin = max((longSide * (paddingRatio + spaceRatio)).rounded(), (longSide * spaceRatio).rounded(.up) + 1)
        cropRect = subjectBounds.rect.insetBy(dx: -margin, dy: -margin)
        let size = PhotoResizer.outputPixelSize(cropSize: cropRect.size, maxPixelLength: max(options.maxPixelLength, 1))
        outputWidth = size.width
        outputHeight = size.height
        scale = CGFloat(max(size.width, size.height)) / max(cropRect.width, cropRect.height)
        outlineWidth = longSide * outlineRatio * scale
    }

    /// 余白・ふちの割合。負の値・NaN は 0、1 より大きい値は 1（被写体の長い辺と同じ幅まで）にする。
    static func ratio(_ value: CGFloat) -> CGFloat {
        value.isFinite ? min(max(value, 0), 1) : 0
    }

    /// 作業用の画像（幅 `imageWidth`・高さ `imageHeight`）を、書き出す画像に描く矩形（CGContext の y が上向きの座標）。
    func imageRect(imageWidth: Int, imageHeight: Int) -> CGRect {
        let outputHeight = CGFloat(outputHeight)
        return CGRect(
            x: -cropRect.minX * scale,
            y: outputHeight - (CGFloat(imageHeight) - cropRect.minY) * scale,
            width: CGFloat(imageWidth) * scale,
            height: CGFloat(imageHeight) * scale
        )
    }
}

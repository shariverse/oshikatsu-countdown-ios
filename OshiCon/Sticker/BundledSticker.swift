//
//  BundledSticker.swift
//  OshiCon
//

import CoreGraphics
import Foundation
import ImageIO

/// アプリに同梱するステッカー（1.5.0 のデザインのキャンバスで描いた絵。#397）。初めて起動したときに棚に入れる
/// （`AppearanceStore.addBundledStickers(_:bundle:)`）。入れた後は、作ったステッカーと同じく置けて、棚から消せる。
///
/// 絵の元は `docs/design/stickers/*.svg`、同梱する透過の PNG は `OshiCon/Sticker/Bundled/`（`scripts/make-bundled-stickers.py` で書き出す）。
/// 棚に入れるときに、作ったステッカーと同じ形（`StickerExportOptions.shelf`）に描き直す（`StickerRenderer.shelfImage(fromTransparent:)`）。
nonisolated struct BundledSticker: Equatable, Identifiable, Sendable {
    /// 棚に入れたかを覚えるための名前（`AppearanceSettings.addedBundledStickerIDs`）。一度配ったら変えない。
    let id: String
    /// 同梱する PNG の名前（拡張子なし。バンドルの中で重ならない名前）。
    let resourceName: String

    /// クマのぬい。
    static let bear = Self(id: "bear", resourceName: "BundledSticker-Bear")
    /// ウサギのぬい。
    static let rabbit = Self(id: "rabbit", resourceName: "BundledSticker-Rabbit")
    /// ペンライト。
    static let penlight = Self(id: "penlight", resourceName: "BundledSticker-Penlight")
    /// うちわ。
    static let uchiwa = Self(id: "uchiwa", resourceName: "BundledSticker-Uchiwa")

    /// 同梱するステッカー。初めて入れるときは、棚にこの順で並ぶ（先頭がクマのぬい）。
    /// 絵を足すときは末尾に足す（更新した人の棚には、まだ入れていない絵だけを足す）。
    static let all: [Self] = [.bear, .rabbit, .penlight, .uchiwa]

    /// 同梱する PNG の場所。無ければ nil。
    func url(in bundle: Bundle) -> URL? {
        bundle.url(forResource: resourceName, withExtension: "png")
    }

    /// 棚に入れる PNG（作ったステッカーと同じ形）。同梱の PNG が無い・読めない・描けなければ nil。重いので、メインアクターの外で作る。
    @concurrent
    func shelfPNGData(in bundle: Bundle) async -> Data? {
        guard let url = url(in: bundle),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let shelfImage = StickerRenderer.shelfImage(fromTransparent: image) else {
            return nil
        }
        return StickerRenderer.pngData(from: shelfImage)
    }
}

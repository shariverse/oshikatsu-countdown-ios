//
//  StickerImageCache.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 地と置く画面に描くステッカーの画像を、読んだ大きさと白いふちごとに覚えておく。
///
/// 同じステッカーを、ホームの地・透かすカードの後ろ（地を描き直す）・置く画面で何度も読んだり、ふちを付け直したりしないようにする。
/// ステッカーのファイルは名前（`<UUID>.png`）ごとに中身が変わらないので、消すまで覚えていてよい。メモリが足りなくなれば OS が捨てる（`NSCache`）。
nonisolated final class StickerImageCache: @unchecked Sendable {
    /// アプリで共有するもの。
    static let shared = StickerImageCache()

    /// 読む長い辺（画素）の段。大きさを少し変えるたびに読み直さないよう、要る大きさ以上のいちばん小さい段で読む。
    static let pixelLengthSteps = [128, 256, 384, 512, 768, StickerExportOptions.defaultMaxPixelLength]

    /// 覚えておく画像の数の目安（1 枚は大きくて約 4MB）。
    static let countLimit = 40

    private let cache = NSCache<Key, Entry>()

    init() {
        cache.countLimit = Self.countLimit
    }

    /// 長い辺 `side`（pt）のステッカーを、画面の倍率 `displayScale` で描くときに読む長い辺（画素）。
    static func pixelLength(side: CGFloat, displayScale: CGFloat) -> Int {
        let scale = displayScale.isFinite && displayScale > 0 ? displayScale : 1
        let needed = side.isFinite ? max(side, 0) * scale : 0
        return pixelLengthSteps.first { CGFloat($0) >= needed } ?? StickerExportOptions.defaultMaxPixelLength
    }

    /// 置き場所 `library` のステッカー `fileName` を、長い辺 `pixelLength` 以下に縮めて読む。`hasOutline` なら白いふちを付ける。
    /// 覚えていればそれを返す。読めなければ nil。メインアクターの外で読む。
    @concurrent
    func image(fileName: String, hasOutline: Bool, pixelLength: Int, library: StickerLibrary) async -> CGImage? {
        let key = Key(directory: library.directory, fileName: fileName, pixelLength: pixelLength, hasOutline: hasOutline)
        if let cached = cache.object(forKey: key) {
            return cached.image
        }
        let image: CGImage?
        if hasOutline {
            let plain = await self.image(fileName: fileName, hasOutline: false, pixelLength: pixelLength, library: library)
            image = plain.flatMap { StickerRenderer.outlined($0) }
        } else {
            image = await library.loadImage(fileName: fileName, maxPixelLength: pixelLength)
        }
        if let image {
            cache.setObject(Entry(image: image), forKey: key)
        }
        return image
    }

    /// 覚えている画像をすべて捨てる（テスト）。
    func removeAll() {
        cache.removeAllObjects()
    }

    nonisolated private final class Key: NSObject {
        let directory: URL
        let fileName: String
        let pixelLength: Int
        let hasOutline: Bool

        init(directory: URL, fileName: String, pixelLength: Int, hasOutline: Bool) {
            self.directory = directory
            self.fileName = fileName
            self.pixelLength = pixelLength
            self.hasOutline = hasOutline
        }

        override var hash: Int {
            var hasher = Hasher()
            hasher.combine(directory)
            hasher.combine(fileName)
            hasher.combine(pixelLength)
            hasher.combine(hasOutline)
            return hasher.finalize()
        }

        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? Key else {
                return false
            }
            return directory == other.directory
                && fileName == other.fileName
                && pixelLength == other.pixelLength
                && hasOutline == other.hasOutline
        }
    }

    nonisolated private final class Entry {
        let image: CGImage

        init(image: CGImage) {
            self.image = image
        }
    }
}

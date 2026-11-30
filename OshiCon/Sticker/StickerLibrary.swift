//
//  StickerLibrary.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 書き出したステッカー（透過の PNG）の置き場所（App Group のコンテナの Stickers。推しの写真と背景の写真の Photos の隣）。
/// 端末の外には出さない。どこに何枚置くかの設定は、着せ替えの設定（`AppearanceSettings`）に持つ。
nonisolated struct StickerLibrary: Sendable {
    /// アプリのステッカーの置き場所。
    static let shared = Self()

    /// ステッカーのファイルを置くディレクトリ。
    let directory: URL

    init(directory: URL = AppGroupContainer.stickersDirectory) {
        self.directory = directory
    }

    /// ステッカーの PNG を保存し、ファイル名（`<UUID>.png`）を返す。メインアクターの外で書く。
    @concurrent
    func save(pngData: Data) async throws -> String {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileName = "\(UUID().uuidString).png"
        try pngData.write(to: url(for: fileName), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return fileName
    }

    /// ステッカーを消す。置き場所の外を指すファイル名は消さない。無ければ何もしない。
    func delete(fileName: String) {
        guard Self.isValidFileName(fileName) else {
            return
        }
        try? FileManager.default.removeItem(at: url(for: fileName))
    }

    /// ステッカーのファイルの場所。
    func url(for fileName: String) -> URL {
        directory.appending(path: fileName, directoryHint: .notDirectory)
    }

    /// 表示用に、長い辺 `maxPixelLength` 以下に縮めて読む。置き場所の外を指すファイル名や、読めなければ nil。
    @concurrent
    func loadImage(fileName: String, maxPixelLength: Int) async -> CGImage? {
        guard Self.isValidFileName(fileName) else {
            return nil
        }
        return PhotoResizer.image(contentsOf: url(for: fileName), maxPixelLength: maxPixelLength)
    }

    /// 保存で付けるファイル名（`<UUID>.png`）か。ディレクトリの外を指す名前を弾く。
    static func isValidFileName(_ fileName: String) -> Bool {
        guard fileName.hasSuffix(".png") else {
            return false
        }
        return UUID(uuidString: String(fileName.dropLast(4))) != nil
    }
}

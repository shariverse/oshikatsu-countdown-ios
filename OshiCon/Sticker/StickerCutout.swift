//
//  StickerCutout.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// ステッカーを作る写真（向きを反映して縮めた作業用の画像）と、被写体を探した結果。
nonisolated struct StickerSource: Sendable {
    /// 作業用の画像。EXIF の向きを画素に反映してある（左上が原点で、見たとおりの向き）。
    let image: CGImage
    /// 被写体を探した結果。マスクは `image` と同じ大きさ。
    let detection: StickerDetectionResult

    /// 手直しを始める。被写体が見つかればすべての被写体を選んだ状態、見つからない・探せなかったときはすべて透明（戻すのブラシで塗る）。
    func makeEditor() -> StickerMaskEditor {
        if case .found(let subjects) = detection {
            return StickerMaskEditor(subjects: subjects)
        }
        return StickerMaskEditor(width: image.width, height: image.height)
    }
}

/// 写真から被写体を切り抜いて、ステッカーにする流れの入口。
///
/// 1. `prepare(data:detector:maxWorkingPixelLength:)` で、写真を作業用の大きさに縮めて読み、被写体を探す（`StickerSource`）
/// 2. `StickerSource.makeEditor()` の `StickerMaskEditor` で、被写体を選び、消す・戻すのブラシで手直しする
/// 3. `StickerRenderer.export(image:mask:options:)` で透過の PNG に書き出し、`StickerLibrary.save(pngData:)` で保存する
///
/// どれも端末の中だけで行い、通信しない。
nonisolated enum StickerCutout {
    /// 作業用の画像の長い辺の上限（画素）。4800 万画素の写真でも、この大きさまで縮めて読む（RGBA で 約 16MB、マスク 1 つ 約 4MB）。
    /// 書き出すステッカーの上限（`StickerExportOptions.defaultMaxPixelLength`）の 2 倍にし、写真の中で小さく写った被写体も粗くならないようにする。
    static let maxWorkingPixelLength = 2_048

    /// 写真のデータ（HEIC・JPEG・PNG など）を、向きを反映して長い辺 `maxWorkingPixelLength` 以下に縮めて読み（拡大はしない）、被写体を探す。
    /// 写真を読めなければ nil。重いので、メインアクターの外で行う。
    @concurrent
    static func prepare(
        data: Data,
        detector: some StickerSubjectDetecting,
        maxWorkingPixelLength: Int = maxWorkingPixelLength
    ) async -> StickerSource? {
        guard let image = PhotoResizer.image(data: data, maxPixelLength: maxWorkingPixelLength) else {
            return nil
        }
        var detection = detector.detectSubjects(in: image)
        if case .found(let subjects) = detection, subjects.width != image.width || subjects.height != image.height {
            detection = .failed(.unexpectedMask)
        }
        return StickerSource(image: image, detection: detection)
    }
}

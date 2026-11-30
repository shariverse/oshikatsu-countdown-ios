//
//  StickerSubjectDetector.swift
//  OshiCon
//

import CoreGraphics
import Foundation
import os
import Vision

/// 写真から被写体を探す（切り抜きの差し替え口）。
///
/// 端末では Vision（`VisionStickerSubjectDetector`）、テストと Simulator では決まったマスクを返す偽物（`FixedStickerSubjectDetector`）。
/// どちらを使うかは `StickerSubjectDetection.forLaunch()`。
nonisolated protocol StickerSubjectDetecting: Sendable {
    /// 向きを反映した画像 `image` から被写体を探す。マスクは `image` と同じ大きさ。
    /// 重いので、メインアクターの外（`StickerCutout.prepare(data:detector:maxWorkingPixelLength:)` の中）で呼ぶ。
    func detectSubjects(in image: CGImage) -> StickerDetectionResult
}

/// Vision の前景のインスタンスのマスク（`VNGenerateForegroundInstanceMaskRequest`。iOS 17 から）で被写体を探す。
///
/// 端末の中の画像認識で、通信しない。被写体ごとに、写真と同じ大きさのなめらかなマスク（`generateScaledMaskForImage`）を作る。
/// Simulator では Vision が推論の環境を作れず失敗する（`StickerDetectionFailure.vision(code: 9)`）。docs/sticker.md の「Simulator」
nonisolated struct VisionStickerSubjectDetector: StickerSubjectDetecting {
    private static let logger = Logger(subsystem: "jp.shilokuma.OshiCon", category: "StickerSubjectDetector")

    func detectSubjects(in image: CGImage) -> StickerDetectionResult {
        guard !Task.isCancelled else {
            return .failed(.cancelled)
        }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up)
        do {
            try handler.perform([request])
            guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
                return .noSubject
            }
            var masks: [StickerMask] = []
            for instance in observation.allInstances {
                guard !Task.isCancelled else {
                    return .failed(.cancelled)
                }
                let buffer = try observation.generateScaledMaskForImage(forInstances: IndexSet(integer: instance), from: handler)
                guard let mask = StickerMask(pixelBuffer: buffer), mask.width == image.width, mask.height == image.height else {
                    return .failed(.unexpectedMask)
                }
                masks.append(mask)
            }
            return StickerSubjects(masks: masks).map(StickerDetectionResult.found) ?? .noSubject
        } catch {
            let code = (error as NSError).code
            Self.logger.error("被写体を探せなかった（Vision のエラー \(code)）")
            return .failed(.vision(code: code))
        }
    }
}

/// どの被写体の探し方を使うか。
nonisolated enum StickerSubjectDetection {
    private static let logger = Logger(subsystem: "jp.shilokuma.OshiCon", category: "StickerSubjectDetector")

    /// 起動したときの探し方。
    /// - `-useTestStickerCutout`（メモリ上のストアのときだけ。`LaunchOptions.testStickerCutoutOutcome`）なら、その結果を返す偽物
    /// - Simulator なら、被写体が 2 つの偽物（Vision が Simulator で動かないため。画面を作って確かめられるように）
    /// - ほかは Vision
    static func forLaunch(
        testOutcome: FixedStickerSubjectDetector.Outcome? = LaunchOptions.testStickerCutoutOutcome,
        isSimulator: Bool = isRunningOnSimulator
    ) -> any StickerSubjectDetecting {
        if let testOutcome {
            return FixedStickerSubjectDetector(outcome: testOutcome)
        }
        if isSimulator {
            logger.notice("Simulator では Vision の切り抜きが動かないため、決まったマスクを返す偽物を使う")
            return FixedStickerSubjectDetector(outcome: .subjects)
        }
        return VisionStickerSubjectDetector()
    }

    /// Simulator で動いているか。
    static var isRunningOnSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }
}

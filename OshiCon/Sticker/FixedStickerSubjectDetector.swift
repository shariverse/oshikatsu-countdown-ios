//
//  FixedStickerSubjectDetector.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 決まった結果を返す、被写体の探し方の偽物（テスト・UI テスト・Simulator）。
///
/// 被写体は、画像の大きさに合わせた 2 つの楕円（左寄りに大きいもの、右寄りに小さいもの）。ふちは 2 画素でなめらかにする。
nonisolated struct FixedStickerSubjectDetector: StickerSubjectDetecting {
    /// 返す結果。
    enum Outcome: String, CaseIterable, Sendable {
        /// 被写体が 2 つ見つかる。
        case subjects
        /// 被写体が見つからない。
        case noSubject
        /// 探せない（Simulator の Vision と同じ失敗）。
        case failure
    }

    /// 被写体の楕円（画像の幅と高さに対する割合）。
    struct Ellipse: Equatable, Sendable {
        let centerX: CGFloat
        let centerY: CGFloat
        let radiusX: CGFloat
        let radiusY: CGFloat
    }

    /// 偽物が返す被写体。1 つ目は左寄りの大きい楕円、2 つ目は右寄りの小さい楕円。
    static let ellipses = [
        Ellipse(centerX: 0.32, centerY: 0.5, radiusX: 0.22, radiusY: 0.34),
        Ellipse(centerX: 0.75, centerY: 0.56, radiusX: 0.15, radiusY: 0.22)
    ]
    /// 楕円のふちをなめらかにする幅（画素）。
    static let edgeWidth: CGFloat = 2

    var outcome: Outcome = .subjects

    func detectSubjects(in image: CGImage) -> StickerDetectionResult {
        switch outcome {
        case .subjects:
            Self.subjects(width: image.width, height: image.height).map(StickerDetectionResult.found) ?? .noSubject
        case .noSubject:
            .noSubject
        case .failure:
            .failed(.vision(code: 9))
        }
    }

    /// 幅 `width`・高さ `height` の画像の被写体（`ellipses`。半径は 1 画素以上）。楕円が 1 画素も覆わなければ nil。
    static func subjects(width: Int, height: Int) -> StickerSubjects? {
        StickerSubjects(masks: ellipses.map { mask(of: $0, width: width, height: height) })
    }

    /// 楕円 `ellipse` のマスク。
    static func mask(of ellipse: Ellipse, width: Int, height: Int) -> StickerMask {
        var mask = StickerMask(width: width, height: height)
        let centerX = ellipse.centerX * CGFloat(width)
        let centerY = ellipse.centerY * CGFloat(height)
        let radiusX = max(ellipse.radiusX * CGFloat(width), 1)
        let radiusY = max(ellipse.radiusY * CGFloat(height), 1)
        let shortRadius = min(radiusX, radiusY)
        for row in 0..<mask.height {
            for column in 0..<mask.width {
                let offsetX = (CGFloat(column) + 0.5 - centerX) / radiusX
                let offsetY = (CGFloat(row) + 0.5 - centerY) / radiusY
                // 楕円のふちからの距離（画素）を短い半径で近似し、内側 `edgeWidth` で 255 から 0 に下げる
                let inside = (1 - (offsetX * offsetX + offsetY * offsetY).squareRoot()) * shortRadius
                let coverage = min(max(inside / edgeWidth, 0), 1)
                mask[column, row] = UInt8((coverage * 255).rounded())
            }
        }
        return mask
    }
}

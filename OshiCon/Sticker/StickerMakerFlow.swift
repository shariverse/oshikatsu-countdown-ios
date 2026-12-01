//
//  StickerMakerFlow.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// ステッカーを作る画面の手順と決まり（1.5.0 のデザインのキャンバスの C1〜C6）。画面から切り離してテストする。
nonisolated enum StickerMakerFlow {
    /// 作る画面の手順。上に「切り抜く」「手直し」「仕上げ」を出す。
    enum Phase: Equatable, Sendable {
        /// 写真から被写体を探している（C1）。
        case detecting
        /// 被写体が複数見つかり、ステッカーにするものを選ぶ（C2）。
        case selecting
        /// 切り抜けなかった・端末が対応していない（C6）。
        case failed
        /// 消す・戻すのブラシで手直しする（C3・C4）。
        case editing
        /// 白いふちと影を選んで保存する（C5）。
        case finishing

        /// 上に出す手順の番号（1: 切り抜く、2: 手直し、3: 仕上げ）。
        var step: Int {
            switch self {
            case .detecting, .selecting, .failed:
                1
            case .editing:
                2
            case .finishing:
                3
            }
        }
    }

    /// 手直しの地。切り抜いた形のふちの残りを確かめる。
    enum Ground: String, CaseIterable, Sendable {
        /// 市松（既定）。
        case checker
        /// 明るい地。
        case light
        /// 暗い地。
        case dark
    }

    /// ブラシの太さ（pt。画面で見える太さ）の範囲と既定。
    static let brushDiameterRange: ClosedRange<CGFloat> = 8...80
    static let defaultBrushDiameter: CGFloat = 24
    /// ブラシのふちのぼかし（太さに対する割合）。
    static let brushSoftness: CGFloat = 0.35

    /// 2 本指の拡大の範囲（写真が枠に収まる大きさに対する倍率）。
    static let zoomRange: ClosedRange<CGFloat> = 1...8

    /// 戻すのブラシのときに薄く見せる元の写真の不透明度。
    static let originalOpacity = 0.3

    /// 被写体をタップしたとき、少し外でも選べる幅（pt。画面で見える幅）。
    static let tapTolerance: CGFloat = 12

    /// 切り抜いた後の手順。被写体が 1 つなら手直し、複数なら選ぶ、見つからない・探せないなら切り抜けなかった。
    static func phase(after detection: StickerDetectionResult) -> Phase {
        switch detection {
        case .found(let subjects):
            subjects.count > 1 ? .selecting : .editing
        case .noSubject, .failed:
            .failed
        }
    }

    /// 画面で `diameter` pt に見えるブラシの、作業用の画像の画素での太さ。`pointsPerPixel` は今の拡大での、画素 1 つの pt。
    static func brushPixelDiameter(_ diameter: CGFloat, pointsPerPixel: CGFloat) -> CGFloat {
        let value = diameter.isFinite ? diameter : defaultBrushDiameter
        let clamped = min(max(value, brushDiameterRange.lowerBound), brushDiameterRange.upperBound)
        guard pointsPerPixel.isFinite, pointsPerPixel > 0 else {
            return clamped
        }
        return clamped / pointsPerPixel
    }

    /// 拡大の倍率を範囲に収める。
    static func zoom(_ value: CGFloat) -> CGFloat {
        value.isFinite ? min(max(value, zoomRange.lowerBound), zoomRange.upperBound) : zoomRange.lowerBound
    }

    /// 大きさ `imageSize`（画素）の写真を、大きさ `viewSize`（pt）の枠に、倍率 `zoom` と移動 `pan`（pt）で置いたときの矩形（枠の座標）。
    /// 倍率 1 で枠に収め、中央に置く。拡大していても、写真が枠から離れすぎないよう移動を収める（写真の半分までは枠の外に出せる）。
    static func imageRect(imageSize: CGSize, viewSize: CGSize, zoom: CGFloat, pan: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, viewSize.width > 0, viewSize.height > 0 else {
            return .zero
        }
        let fit = min(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
        let scale = fit * Self.zoom(zoom)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let limitX = max((size.width - viewSize.width) / 2, 0) + size.width / 2
        let limitY = max((size.height - viewSize.height) / 2, 0) + size.height / 2
        let panX = min(max(pan.width.isFinite ? pan.width : 0, -limitX), limitX)
        let panY = min(max(pan.height.isFinite ? pan.height : 0, -limitY), limitY)
        return CGRect(
            x: (viewSize.width - size.width) / 2 + panX,
            y: (viewSize.height - size.height) / 2 + panY,
            width: size.width,
            height: size.height
        )
    }

    /// 枠の座標の点 `point` を、矩形 `imageRect` に置いた大きさ `imageSize` の写真の画素の座標にする。
    static func pixelPoint(_ point: CGPoint, imageRect: CGRect, imageSize: CGSize) -> CGPoint {
        guard imageRect.width > 0, imageRect.height > 0 else {
            return .zero
        }
        return CGPoint(
            x: (point.x - imageRect.minX) * imageSize.width / imageRect.width,
            y: (point.y - imageRect.minY) * imageSize.height / imageRect.height
        )
    }

    /// 選んだ被写体の数（`.all` は全部）。
    static func selectedCount(_ selection: StickerSubjectSelection, subjectCount: Int) -> Int {
        switch selection {
        case .all:
            subjectCount
        case .subjects(let indices):
            indices.filter { $0 >= 0 && $0 < subjectCount }.count
        }
    }

    /// マスクに、ステッカーにできる画素（書き出しで被写体に数える不透明度）があるか。無ければ仕上げに進めない。
    static func hasSubjectPixels(_ mask: StickerMask) -> Bool {
        mask.bounds(threshold: StickerRenderer.boundsThreshold) != nil
    }
}

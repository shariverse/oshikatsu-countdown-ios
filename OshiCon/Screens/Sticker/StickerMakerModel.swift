//
//  StickerMakerModel.swift
//  OshiCon
//

import CoreGraphics
import Foundation
import Observation

/// ステッカーを作る画面の状態。写真を読んで被写体を探し（`StickerCutout`）、選ぶ・手直しする（`StickerMaskEditor`）・書き出す（`StickerRenderer`）。
/// 手順の決まりは `StickerMakerFlow`。
@Observable
final class StickerMakerModel {
    /// 今の手順。
    private(set) var phase = StickerMakerFlow.Phase.detecting
    /// 探している間に見せる写真（作業用の画像を読む前に、小さく読む）。
    private(set) var photo: CGImage?
    /// 作業用の画像と、被写体を探した結果。
    private(set) var source: StickerSource?
    /// 被写体ごとのマスクの画像（選ぶ手順で、選んだ被写体を光らせるのに使う）。
    private(set) var subjectMaskImages: [CGImage] = []
    /// 選んでいる被写体。
    private(set) var selection = StickerSubjectSelection.all
    /// 手直し。
    private(set) var editor: StickerMaskEditor?
    /// 今の形（描いている途中の筆跡を含む）の画像。白が残す所。
    private(set) var maskImage: CGImage?
    /// 描いている途中の筆跡。
    private var stroke: StickerBrushStroke?
    private var coverage: StickerStrokeCoverage?

    /// ブラシの種類（消す・戻す）。
    var brushMode = StickerBrushMode.erase
    /// ブラシの太さ（pt。画面で見える太さ）。
    var brushDiameter = StickerMakerFlow.defaultBrushDiameter
    /// 手直しの地。
    var ground = StickerMakerFlow.Ground.checker
    /// 戻すのブラシのときに、元の写真を薄く見せるか。
    var showsOriginal = true
    /// 指で塗っているときの、指の下の点（作業用の画像の画素）。虫めがねに使う。
    private(set) var touchPoint: CGPoint?

    /// 書き出したステッカー（白いふちなし。`StickerExportOptions.shelf`）。
    private(set) var export: StickerExport?
    /// 書き出したステッカーに白いふちを付けたもの（仕上げの見本）。
    private(set) var outlinedImage: CGImage?
    /// 白いふちを付けるか（既定は ON）。
    var hasOutline = true
    /// 影を落とすか（既定は ON）。
    var hasShadow = true
    /// 書き出し・保存の途中か。
    private(set) var isWorking = false

    @ObservationIgnored private let detector: any StickerSubjectDetecting

    init(detector: any StickerSubjectDetecting = StickerSubjectDetection.forLaunch()) {
        self.detector = detector
    }

    /// 見つかった被写体。
    var subjects: StickerSubjects? {
        guard case .found(let subjects) = source?.detection else {
            return nil
        }
        return subjects
    }

    /// 選んでいる被写体の数。
    var selectedCount: Int {
        StickerMakerFlow.selectedCount(selection, subjectCount: subjects?.count ?? 0)
    }

    /// 手直しから仕上げに進めるか（残す所があるか）。
    var canFinish: Bool {
        guard let editor else {
            return false
        }
        return StickerMakerFlow.hasSubjectPixels(editor.mask)
    }

    // MARK: - 読む・探す

    /// 写真のデータ `data` を読み、被写体を探す。読めなければ切り抜けなかった手順にする。
    func load(data: Data) async {
        phase = .detecting
        photo = nil
        source = nil
        editor = nil
        export = nil
        outlinedImage = nil
        maskImage = nil
        subjectMaskImages = []
        selection = .all
        photo = await Self.previewImage(data: data)
        guard let prepared = await StickerCutout.prepare(data: data, detector: detector) else {
            phase = .failed
            return
        }
        source = prepared
        if let subjects {
            subjectMaskImages = subjects.masks.compactMap { $0.grayscaleImage() }
        }
        switch StickerMakerFlow.phase(after: prepared.detection) {
        case .editing:
            startEditing()
        case let next:
            phase = next
        }
    }

    @concurrent
    private static func previewImage(data: Data) async -> CGImage? {
        PhotoResizer.image(data: data, maxPixelLength: 1_200)
    }

    // MARK: - 選ぶ

    /// 画素の点 `point` の被写体を、選ぶ・外す。`tolerance` は少し外でも選べる幅（画素）。
    func toggleSubject(at point: CGPoint, tolerance: CGFloat) {
        guard let subjects, let index = subjects.subject(at: point, tolerance: tolerance) else {
            return
        }
        toggleSubject(index)
    }

    /// 被写体 `index` を、選ぶ・外す。
    func toggleSubject(_ index: Int) {
        guard let subjects else {
            return
        }
        selection = selection.toggling(index, count: subjects.count)
    }

    /// すべての被写体を選ぶ。
    func selectAll() {
        selection = .all
    }

    /// 選んだ被写体で手直しに進む。
    func startEditing() {
        guard let source else {
            return
        }
        var editor = source.makeEditor()
        editor.select(selection)
        self.editor = editor
        brushMode = .erase
        phase = .editing
        refreshMask()
    }

    /// 何も無い所から、残す所をブラシで塗って作る。
    func startBrushOnly() {
        guard let source else {
            return
        }
        editor = StickerMaskEditor(width: source.image.width, height: source.image.height)
        brushMode = .restore
        showsOriginal = true
        phase = .editing
        refreshMask()
    }

    // MARK: - 手直し

    /// 画素の点 `point` から、太さ `pixelDiameter`（画素）で塗り始める。
    func beginStroke(at point: CGPoint, pixelDiameter: CGFloat) {
        guard let editor else {
            return
        }
        let stroke = StickerBrushStroke(mode: brushMode, points: [point], diameter: pixelDiameter, softness: StickerMakerFlow.brushSoftness)
        self.stroke = stroke
        coverage = StickerStrokeCoverage(stroke: stroke, width: editor.width, height: editor.height)
        touchPoint = point
        refreshPreview()
    }

    /// 塗っている筆を、画素の点 `point` まで伸ばす。
    func continueStroke(to point: CGPoint) {
        guard var stroke, var coverage, let last = stroke.points.last else {
            return
        }
        stroke.points.append(point)
        coverage.addSegment(from: last, to: point, of: stroke)
        self.stroke = stroke
        self.coverage = coverage
        touchPoint = point
        refreshPreview()
    }

    /// 塗り終える。筆跡を手直しに足す。
    func endStroke() {
        defer {
            stroke = nil
            coverage = nil
            touchPoint = nil
        }
        guard let stroke else {
            return
        }
        editor?.apply(stroke)
        refreshMask()
    }

    /// 塗っている途中の筆跡を捨てる（2 本指の操作を始めたとき）。
    func cancelStroke() {
        stroke = nil
        coverage = nil
        touchPoint = nil
        refreshMask()
    }

    func undo() {
        editor?.undo()
        refreshMask()
    }

    func redo() {
        editor?.redo()
        refreshMask()
    }

    /// 塗った跡をすべて消し、自動で切り抜いた形に戻す。
    func resetToAutomatic() {
        editor?.clearStrokes()
        refreshMask()
    }

    private func refreshMask() {
        maskImage = editor?.mask.grayscaleImage()
    }

    private func refreshPreview() {
        guard let editor, let coverage else {
            return
        }
        maskImage = editor.previewMask(with: coverage, mode: brushMode).grayscaleImage()
    }

    // MARK: - 仕上げ

    /// 手直しした形で書き出し、仕上げに進む。書き出せなければ進まない。
    func finish() async {
        guard let source, let editor, !isWorking else {
            return
        }
        isWorking = true
        defer {
            isWorking = false
        }
        guard let export = await StickerRenderer.export(image: source.image, mask: editor.mask, options: .shelf) else {
            return
        }
        self.export = export
        outlinedImage = await Self.outlined(export.image)
        phase = .finishing
    }

    @concurrent
    private static func outlined(_ image: CGImage) async -> CGImage? {
        StickerRenderer.outlined(image)
    }

    /// 仕上げから手直しに戻る。
    func backToEditing() {
        phase = .editing
    }

    /// 書き出したステッカーを棚に保存する。棚がいっぱい・書き出していなければ nil。
    func save(to store: AppearanceStore) async throws -> ShelfSticker? {
        guard let export, !isWorking else {
            return nil
        }
        isWorking = true
        defer {
            isWorking = false
        }
        return try await store.addSticker(pngData: export.pngData, hasOutline: hasOutline, hasShadow: hasShadow)
    }
}

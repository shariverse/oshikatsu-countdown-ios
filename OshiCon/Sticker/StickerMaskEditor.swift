//
//  StickerMaskEditor.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 自動の切り抜きに、消す・戻すのブラシの筆跡を重ねて、ステッカーの不透明度（`mask`）を作る。元に戻す・やり直しができる。
///
/// - 今のマスク = 選んだ被写体を合わせたマスク（`StickerSubjects.mask(for:)`。被写体が無ければすべて透明）に、筆跡を描いた順に重ねたもの
/// - 被写体を選び直しても、それまでの筆跡は残し、下のマスクだけを替える（選び直しも元に戻せる）
/// - 元に戻すときは、筆跡 `checkpointInterval` 本ごとに控えた途中の結果から描き直す（筆跡が多くても重くならないように）。
///   控えは新しいほうから `maximumCheckpoints` 個まで持つ（作業用の画像が 2048 × 1536 なら 1 個 約 3MB）
///
/// 座標・太さは作業用の画像の画素。画面の点から直すのは画面の側。
nonisolated struct StickerMaskEditor: Sendable {
    /// 途中の結果を控える間隔（筆跡の本数）。
    static let checkpointInterval = 8
    /// 途中の結果を控える数。
    static let maximumCheckpoints = 4

    /// 元に戻す・やり直しの 1 手。
    enum Change: Equatable, Sendable {
        /// 筆跡を 1 本描いた。
        case stroke(StickerBrushStroke)
        /// 被写体を選び直した。
        case selection(from: StickerSubjectSelection, to: StickerSubjectSelection)
        /// 筆跡をすべて消した（消した筆跡を持つ）。
        case clearStrokes([StickerBrushStroke])
    }

    /// 途中の結果。筆跡を `strokeCount` 本重ねたマスク。
    private struct Checkpoint: Sendable {
        let strokeCount: Int
        let mask: StickerMask
    }

    let width: Int
    let height: Int
    /// 自動の切り抜きで見つかった被写体。見つからなかった・探せなかったときは nil（すべて透明から、戻すのブラシで塗る）。
    let subjects: StickerSubjects?
    /// 選んでいる被写体。
    private(set) var selection: StickerSubjectSelection
    /// 重ねている筆跡（描いた順）。
    private(set) var strokes: [StickerBrushStroke] = []
    /// 今のマスク（ステッカーの不透明度）。
    private(set) var mask: StickerMask
    /// 選んだ被写体を合わせたマスク（筆跡を重ねる前）。
    private var selectionMask: StickerMask
    private var checkpoints: [Checkpoint] = []
    private var undoStack: [Change] = []
    private var redoStack: [Change] = []

    /// 見つかった被写体から始める。はじめは `selection`（既定はすべての被写体）を選ぶ。
    init(subjects: StickerSubjects, selection: StickerSubjectSelection = .all) {
        width = subjects.width
        height = subjects.height
        self.subjects = subjects
        self.selection = selection
        selectionMask = subjects.mask(for: selection)
        mask = selectionMask
    }

    /// 被写体が無い（見つからなかった・探せなかった）写真で、すべて透明から始める。
    init(width: Int, height: Int) {
        let empty = StickerMask(width: width, height: height)
        self.width = empty.width
        self.height = empty.height
        subjects = nil
        selection = .all
        selectionMask = empty
        mask = empty
    }

    /// 元に戻せるか。
    var canUndo: Bool {
        !undoStack.isEmpty
    }

    /// やり直せるか。
    var canRedo: Bool {
        !redoStack.isEmpty
    }

    /// 被写体を選び直す。同じなら何もしない。被写体が無ければ何もしない。
    mutating func select(_ newSelection: StickerSubjectSelection) {
        guard subjects != nil, newSelection != selection else {
            return
        }
        perform(.selection(from: selection, to: newSelection))
    }

    /// 筆跡を 1 本重ねる。点が無ければ何もしない。
    mutating func apply(_ stroke: StickerBrushStroke) {
        guard !stroke.points.isEmpty else {
            return
        }
        perform(.stroke(stroke))
    }

    /// 筆跡をすべて消し、自動の切り抜き（選んだ被写体）に戻す。筆跡が無ければ何もしない。
    mutating func clearStrokes() {
        guard !strokes.isEmpty else {
            return
        }
        perform(.clearStrokes(strokes))
    }

    /// 1 手戻す。
    mutating func undo() {
        guard let change = undoStack.popLast() else {
            return
        }
        revert(change)
        redoStack.append(change)
    }

    /// 戻した 1 手をやり直す。
    mutating func redo() {
        guard let change = redoStack.popLast() else {
            return
        }
        forward(change)
        undoStack.append(change)
    }

    /// 描いている途中の筆跡 `coverage` を、今のマスクに重ねたもの（画面で見せる。今のマスクは変えない）。
    func previewMask(with coverage: StickerStrokeCoverage, mode: StickerBrushMode) -> StickerMask {
        mask.applying(coverage, mode: mode)
    }

    // MARK: - 手を進める・戻す

    private mutating func perform(_ change: Change) {
        forward(change)
        undoStack.append(change)
        redoStack.removeAll()
    }

    private mutating func forward(_ change: Change) {
        switch change {
        case .stroke(let stroke):
            strokes.append(stroke)
            mask.apply(StickerStrokeCoverage(stroke: stroke, width: width, height: height), mode: stroke.mode)
            recordCheckpointIfNeeded()
        case .selection(_, let newSelection):
            selection = newSelection
            rebuildFromSelection()
        case .clearStrokes:
            strokes.removeAll()
            checkpoints.removeAll()
            mask = selectionMask
        }
    }

    private mutating func revert(_ change: Change) {
        switch change {
        case .stroke:
            strokes.removeLast()
            checkpoints.removeAll { $0.strokeCount > strokes.count }
            rebuildFromCheckpoint()
        case .selection(let previous, _):
            selection = previous
            rebuildFromSelection()
        case .clearStrokes(let cleared):
            strokes = cleared
            rebuildFromSelection()
        }
    }

    // MARK: - 描き直し

    /// 選んだ被写体のマスクを作り直し、筆跡をすべて重ね直す（途中の結果も控え直す）。
    private mutating func rebuildFromSelection() {
        selectionMask = subjects?.mask(for: selection) ?? StickerMask(width: width, height: height)
        checkpoints.removeAll()
        mask = selectionMask
        for (index, stroke) in strokes.enumerated() {
            mask.apply(StickerStrokeCoverage(stroke: stroke, width: width, height: height), mode: stroke.mode)
            recordCheckpointIfNeeded(strokeCount: index + 1)
        }
    }

    /// いちばん新しい途中の結果（無ければ選んだ被写体のマスク）から、残りの筆跡を重ね直す。
    /// 重ね直す途中でも途中の結果を控え直し、続けて元に戻すときに最初から描き直さないようにする。
    private mutating func rebuildFromCheckpoint() {
        let start = checkpoints.last
        let startCount = start?.strokeCount ?? 0
        mask = start?.mask ?? selectionMask
        for (offset, stroke) in strokes.dropFirst(startCount).enumerated() {
            mask.apply(StickerStrokeCoverage(stroke: stroke, width: width, height: height), mode: stroke.mode)
            recordCheckpointIfNeeded(strokeCount: startCount + offset + 1)
        }
    }

    /// 筆跡の本数が `checkpointInterval` の倍数になったら、今のマスクを控える。
    private mutating func recordCheckpointIfNeeded(strokeCount: Int? = nil) {
        let count = strokeCount ?? strokes.count
        guard count > 0, count.isMultiple(of: Self.checkpointInterval) else {
            return
        }
        checkpoints.removeAll { $0.strokeCount >= count }
        checkpoints.append(Checkpoint(strokeCount: count, mask: mask))
        if checkpoints.count > Self.maximumCheckpoints {
            checkpoints.removeFirst(checkpoints.count - Self.maximumCheckpoints)
        }
    }
}

//
//  StickerPlacementDraft.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 置く画面で編集している置き方（すべての行き先の下書き）。「完了」で変えた行き先だけを保存し、「キャンセル」で捨てる。
///
/// - 画面の上の切り替えで行き先（画面 × 共通・推しごと）を替えても、ほかの行き先の下書きは残す
/// - 元に戻す・やり直しは行き先をまたいで 1 本。戻すと、その変更をした行き先に切り替える
/// - ドラッグ・2 本指の操作は、1 回の操作を 1 つの変更として戻す（`beginGesture()` の後の `applyGesture(to:_:)`）
/// - 1 つの行き先に置けるのは `StickerPlacementRules.maxStickersPerTarget` 枚まで
nonisolated struct StickerPlacementDraft: Equatable, Sendable {
    /// 元に戻すときに戻す状態。
    private struct Snapshot: Equatable, Sendable {
        let placements: [StickerPlacementTarget: [PlacedSticker]]
        let target: StickerPlacementTarget
        let selectedID: PlacedSticker.ID?
    }

    /// 元に戻せる変更の数。
    static let maxUndoCount = 50

    /// 読み上げの操作で動かす量（枠の幅・高さに対する割合）。
    static let accessibilityMoveStep = 0.05
    /// 読み上げの操作で大きく・小さくする倍率。
    static let accessibilityScaleFactor = 1.15
    /// 読み上げの操作で回す角度（度）。
    static let accessibilityRotationStep = 15.0
    /// 複製したステッカーをずらす量（枠の幅・高さに対する割合）。
    static let duplicateOffset = 0.04

    /// 開いたときの置き方（変えた行き先を見分けるのに使う）。
    private let original: [StickerPlacementTarget: [PlacedSticker]]
    /// 編集している置き方。置いていない行き先は入れない。
    private(set) var placements: [StickerPlacementTarget: [PlacedSticker]]
    /// 今、編集している行き先。
    private(set) var target: StickerPlacementTarget
    /// 選んでいるステッカー。選んでいなければ nil。
    private(set) var selectedID: PlacedSticker.ID?
    private var undoStack: [Snapshot] = []
    private var redoStack: [Snapshot] = []

    /// 設定 `settings` の置き方から始め、行き先 `target` を開く。
    init(settings: AppearanceSettings, target: StickerPlacementTarget) {
        original = settings.stickerPlacements
        placements = settings.stickerPlacements
        self.target = target
    }

    /// 今の行き先に置いたステッカー（並びが重なり順）。
    var stickers: [PlacedSticker] {
        placements[target] ?? []
    }

    /// 選んでいるステッカー。
    var selected: PlacedSticker? {
        selectedID.flatMap { id in stickers.first { $0.id == id } }
    }

    /// 今の行き先にもう足せないか。
    var isFull: Bool {
        stickers.count >= StickerPlacementRules.maxStickersPerTarget
    }

    var canUndo: Bool {
        !undoStack.isEmpty
    }

    var canRedo: Bool {
        !redoStack.isEmpty
    }

    /// 開いたときから変えたか。
    var hasChanges: Bool {
        !changedPlacements.isEmpty
    }

    /// 開いたときから変えた行き先と、その置き方（すべて外した行き先は空）。「完了」で保存する。
    var changedPlacements: [StickerPlacementTarget: [PlacedSticker]] {
        let targets = Set(original.keys).union(placements.keys)
        return targets.reduce(into: [:]) { result, target in
            let current = placements[target] ?? []
            if current != (original[target] ?? []) {
                result[target] = current
            }
        }
    }

    /// 行き先 `target` に置いたステッカー。
    func stickers(for target: StickerPlacementTarget) -> [PlacedSticker] {
        placements[target] ?? []
    }

    // MARK: - 選ぶ・行き先

    /// ステッカー `id` を選ぶ（nil なら選ぶのをやめる）。今の行き先に無ければ選ばない。元に戻す対象にしない。
    mutating func select(_ id: PlacedSticker.ID?) {
        selectedID = id.flatMap { id in stickers.contains { $0.id == id } ? id : nil }
    }

    /// 行き先を替える。選ぶのはやめる。元に戻す対象にしない（下書きはそのまま残す）。
    mutating func switchTarget(to newTarget: StickerPlacementTarget) {
        guard newTarget != target else {
            return
        }
        target = newTarget
        selectedID = nil
    }

    // MARK: - 足す・消す・重なり順

    /// 棚のステッカー `sticker` を今の行き先に足して選ぶ（白いふち・影はそのステッカーの既定）。いっぱいなら足さずに false。
    @discardableResult
    mutating func add(_ sticker: ShelfSticker) -> Bool {
        guard !isFull else {
            return false
        }
        let center = StickerPlacementRules.newCenter(on: target.screen, existingCount: stickers.count)
        let placed = PlacedSticker(sticker: sticker, centerX: center.x, centerY: center.y)
        record()
        placements[target, default: []].append(placed)
        selectedID = placed.id
        return true
    }

    /// ステッカー `id` を複製して、すぐ上（手前）に少しずらして置き、複製したものを選ぶ。いっぱい・無ければ false。
    @discardableResult
    mutating func duplicate(_ id: PlacedSticker.ID) -> Bool {
        guard !isFull, let index = index(of: id) else {
            return false
        }
        let source = stickers[index]
        let copy = PlacedSticker(
            fileName: source.fileName,
            centerX: source.centerX + Self.duplicateOffset,
            centerY: source.centerY + Self.duplicateOffset,
            size: source.size,
            rotation: source.rotation,
            hasOutline: source.hasOutline,
            hasShadow: source.hasShadow
        )
        record()
        placements[target, default: []].insert(copy, at: index + 1)
        selectedID = copy.id
        return true
    }

    /// ステッカー `id` を外す。選んでいたら選ぶのをやめる。
    mutating func delete(_ id: PlacedSticker.ID) {
        guard let index = index(of: id) else {
            return
        }
        record()
        placements[target]?.remove(at: index)
        if placements[target]?.isEmpty == true {
            placements[target] = nil
        }
        if selectedID == id {
            selectedID = nil
        }
    }

    /// ステッカー `id` を 1 つ手前へ。いちばん手前なら何もしない。
    mutating func bringForward(_ id: PlacedSticker.ID) {
        guard let index = index(of: id), index + 1 < stickers.count else {
            return
        }
        record()
        placements[target]?.swapAt(index, index + 1)
    }

    /// ステッカー `id` を 1 つ後ろへ。いちばん後ろなら何もしない。
    mutating func sendBackward(_ id: PlacedSticker.ID) {
        guard let index = index(of: id), index > 0 else {
            return
        }
        record()
        placements[target]?.swapAt(index, index - 1)
    }

    /// ステッカー `id` が、1 つ手前・後ろへ動かせるか。
    func canMove(_ id: PlacedSticker.ID, forward: Bool) -> Bool {
        guard let index = index(of: id) else {
            return false
        }
        return forward ? index + 1 < stickers.count : index > 0
    }

    // MARK: - 変える

    /// ステッカー `id` を `change` で変え、1 つの変更として元に戻せるようにする（ボタン・読み上げの操作）。値は範囲に収める。
    mutating func update(_ id: PlacedSticker.ID, _ change: (inout PlacedSticker) -> Void) {
        guard let index = index(of: id) else {
            return
        }
        var changed = stickers[index]
        change(&changed)
        guard changed != stickers[index] else {
            return
        }
        record()
        placements[target]?[index] = changed
    }

    /// ドラッグ・2 本指の操作を始める。この後の `applyGesture(to:_:)` を、まとめて 1 つの変更として元に戻せるようにする。
    mutating func beginGesture() {
        record()
    }

    /// 操作の途中でステッカー `id` を変える（元に戻す対象には `beginGesture()` で積んだ 1 つだけ）。
    mutating func applyGesture(to id: PlacedSticker.ID, _ change: (inout PlacedSticker) -> Void) {
        guard let index = index(of: id) else {
            return
        }
        change(&placements[target, default: []][index])
    }

    /// 操作を終える。何も変わっていなければ、`beginGesture()` で積んだ変更を捨てる（押しただけで元に戻すが増えないように）。
    mutating func endGesture() {
        guard let last = undoStack.last, last.placements == placements else {
            return
        }
        undoStack.removeLast()
    }

    /// 読み上げの操作: 動かす（`dx`・`dy` は枠の幅・高さに対する割合）。
    mutating func move(_ id: PlacedSticker.ID, dx: Double, dy: Double) {
        update(id) { sticker in
            sticker.centerX += dx
            sticker.centerY += dy
        }
    }

    /// 読み上げの操作: 大きさを `factor` 倍にする。
    mutating func scale(_ id: PlacedSticker.ID, by factor: Double) {
        update(id) { sticker in
            sticker.size *= factor
        }
    }

    /// 読み上げの操作: `degrees` 度回す（正なら時計回り）。
    mutating func rotate(_ id: PlacedSticker.ID, by degrees: Double) {
        update(id) { sticker in
            sticker.rotation += degrees
        }
    }

    // MARK: - 元に戻す・やり直し

    mutating func undo() {
        guard let snapshot = undoStack.popLast() else {
            return
        }
        redoStack.append(current)
        restore(snapshot)
    }

    mutating func redo() {
        guard let snapshot = redoStack.popLast() else {
            return
        }
        undoStack.append(current)
        restore(snapshot)
    }

    private var current: Snapshot {
        Snapshot(placements: placements, target: target, selectedID: selectedID)
    }

    /// 変える前の状態を元に戻すために積む。やり直しは捨てる。
    private mutating func record() {
        undoStack.append(current)
        if undoStack.count > Self.maxUndoCount {
            undoStack.removeFirst(undoStack.count - Self.maxUndoCount)
        }
        redoStack.removeAll()
    }

    private mutating func restore(_ snapshot: Snapshot) {
        placements = snapshot.placements
        target = snapshot.target
        selectedID = snapshot.selectedID
        if let selectedID, !stickers.contains(where: { $0.id == selectedID }) {
            self.selectedID = nil
        }
    }

    private func index(of id: PlacedSticker.ID) -> Int? {
        stickers.firstIndex { $0.id == id }
    }
}

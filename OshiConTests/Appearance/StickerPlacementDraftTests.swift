//
//  StickerPlacementDraftTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

struct StickerPlacementDraftTests {
    private typealias Fixture = StickerPlacementFixtures

    private let minatoID = UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA") ?? UUID()
    private let home = StickerPlacementTarget(screen: .home, scope: .common)
    private let bear = ShelfSticker(fileName: Fixture.bear, hasOutline: false, hasShadow: true)
    private let rabbit = ShelfSticker(fileName: Fixture.rabbit)

    private var detailMinato: StickerPlacementTarget {
        StickerPlacementTarget(screen: .eventDetail, scope: .oshi(minatoID))
    }

    private func settings(placements: [StickerPlacementTarget: [PlacedSticker]] = [:]) -> AppearanceSettings {
        AppearanceSettings(stickerShelf: [bear, rabbit], stickerPlacements: placements)
    }

    @Test("足すと、そのステッカーの既定の白いふち・影で、真ん中からずらして置き、選ぶ。10 枚でいっぱいになる")
    func addUntilFull() {
        var draft = StickerPlacementDraft(settings: settings(), target: home)
        let added = draft.add(bear)
        #expect(added)
        let first = draft.stickers[0]
        #expect(!first.hasOutline && first.hasShadow)
        #expect(first.centerX == 0.5 && first.centerY == 0.5)
        #expect(draft.selectedID == first.id)
        for _ in 1..<StickerPlacementRules.maxStickersPerTarget {
            draft.add(rabbit)
        }
        #expect(draft.isFull)
        let addedWhenFull = draft.add(bear)
        #expect(!addedWhenFull)
        #expect(draft.stickers.count == StickerPlacementRules.maxStickersPerTarget)
        let duplicatedWhenFull = draft.duplicate(first.id)
        #expect(!duplicatedWhenFull)
    }

    @Test("複製はすぐ手前に少しずらして置き、複製したものを選ぶ")
    func duplicate() throws {
        var draft = StickerPlacementDraft(settings: settings(), target: home)
        draft.add(bear)
        draft.add(rabbit)
        let first = draft.stickers[0]
        draft.update(first.id) { $0.rotation = 30 }
        let duplicated = draft.duplicate(first.id)
        #expect(duplicated)
        let copy = draft.stickers[1]
        #expect(copy.id != first.id)
        #expect(copy.fileName == first.fileName)
        #expect(abs(copy.centerX - (first.centerX + StickerPlacementDraft.duplicateOffset)) < 1e-9)
        #expect(copy.rotation == 30)
        #expect(draft.selectedID == copy.id)
        #expect(draft.stickers.map(\.fileName) == [Fixture.bear, Fixture.bear, Fixture.rabbit])
    }

    @Test("前へ・後ろへで重なり順を 1 つずつ入れ替え、端では動かさない")
    func reorder() {
        var draft = StickerPlacementDraft(settings: settings(), target: home)
        draft.add(bear)
        draft.add(rabbit)
        let back = draft.stickers[0].id
        #expect(!draft.canMove(back, forward: false))
        #expect(draft.canMove(back, forward: true))
        draft.bringForward(back)
        #expect(draft.stickers.last?.id == back)
        draft.bringForward(back)
        #expect(draft.stickers.last?.id == back)
        draft.sendBackward(back)
        #expect(draft.stickers.first?.id == back)
    }

    @Test("消すと選ぶのをやめ、すべて消した行き先は外す")
    func delete() {
        var draft = StickerPlacementDraft(settings: settings(), target: home)
        draft.add(bear)
        let id = draft.stickers[0].id
        draft.delete(id)
        #expect(draft.stickers.isEmpty)
        #expect(draft.selectedID == nil)
        #expect(draft.placements.isEmpty)
    }

    @Test("読み上げの操作で動かす・大きさ・傾きを変え、範囲に収める")
    func accessibilityOperations() {
        var draft = StickerPlacementDraft(settings: settings(), target: home)
        draft.add(bear)
        let id = draft.stickers[0].id
        draft.move(id, dx: 0.6, dy: -0.05)
        draft.scale(id, by: 10)
        draft.rotate(id, by: -200)
        let moved = draft.stickers[0]
        #expect(moved.centerX == 1)
        #expect(abs(moved.centerY - 0.45) < 1e-9)
        #expect(moved.size == StickerPlacementRules.sizeRange.upperBound)
        #expect(moved.rotation == 160)
    }

    @Test("ドラッグ・2 本指の操作は、1 回を 1 つの変更として元に戻す。動かさなかった操作は積まない")
    func gestureIsOneUndoStep() {
        var draft = StickerPlacementDraft(settings: settings(), target: home)
        draft.add(bear)
        let id = draft.stickers[0].id
        draft.beginGesture()
        for step in 1...10 {
            draft.applyGesture(to: id) { $0.centerX = 0.5 + Double(step) * 0.01 }
        }
        draft.endGesture()
        #expect(abs(draft.stickers[0].centerX - 0.6) < 1e-9)
        draft.beginGesture()
        draft.endGesture()
        draft.undo()
        #expect(draft.stickers[0].centerX == 0.5)
        draft.undo()
        #expect(draft.stickers.isEmpty)
        #expect(!draft.canUndo)
        draft.redo()
        draft.redo()
        #expect(abs(draft.stickers[0].centerX - 0.6) < 1e-9)
        #expect(!draft.canRedo)
    }

    @Test("元に戻すと、その変更をした行き先に切り替える。新しく変えると、やり直しは捨てる")
    func undoAcrossTargets() {
        var draft = StickerPlacementDraft(settings: settings(), target: home)
        draft.add(bear)
        draft.switchTarget(to: detailMinato)
        #expect(draft.stickers.isEmpty)
        #expect(draft.selectedID == nil)
        draft.add(rabbit)
        draft.switchTarget(to: home)
        draft.undo()
        #expect(draft.target == detailMinato)
        #expect(draft.stickers.isEmpty)
        #expect(draft.canRedo)
        draft.add(bear)
        #expect(!draft.canRedo)
    }

    @Test("変えた行き先だけを保存する。すべて外した行き先は空で、開いたときと同じなら保存しない")
    func changedPlacements() {
        let common = [PlacedSticker(fileName: Fixture.rabbit)]
        var draft = StickerPlacementDraft(settings: settings(placements: [home: common]), target: home)
        #expect(!draft.hasChanges)
        #expect(draft.stickers == common)
        draft.delete(common[0].id)
        draft.switchTarget(to: detailMinato)
        draft.add(bear)
        let changed = draft.changedPlacements
        #expect(changed.keys.sorted { $0.screen.rawValue < $1.screen.rawValue } == [detailMinato, home])
        #expect(changed[home]?.isEmpty == true)
        #expect(changed[detailMinato]?.map(\.fileName) == [Fixture.bear])
        draft.undo()
        draft.undo()
        #expect(!draft.hasChanges)
    }

    @Test("今の行き先に無いステッカーは選ばない")
    func selectOnlyCurrentTarget() {
        var draft = StickerPlacementDraft(settings: settings(), target: home)
        draft.add(bear)
        let id = draft.stickers[0].id
        draft.switchTarget(to: detailMinato)
        draft.select(id)
        #expect(draft.selectedID == nil)
        draft.switchTarget(to: home)
        draft.select(id)
        #expect(draft.selected?.id == id)
    }
}

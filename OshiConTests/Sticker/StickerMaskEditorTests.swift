//
//  StickerMaskEditorTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

struct StickerMaskEditorTests {
    private static func stroke(_ mode: StickerBrushMode, at point: CGPoint, diameter: CGFloat = 6) -> StickerBrushStroke {
        StickerBrushStroke(mode: mode, points: [point], diameter: diameter, softness: 0)
    }

    @Test("はじめはすべての被写体を合わせたマスクで、戻す・やり直す手は無い")
    func initialState() throws {
        let subjects = try StickerSubjectsTests.twoSubjects()
        let editor = StickerMaskEditor(subjects: subjects)
        #expect(editor.selection == .all)
        #expect(editor.mask == subjects.mask(for: .all))
        #expect(!editor.canUndo)
        #expect(!editor.canRedo)
    }

    @Test("消すと被写体の一部が透明になり、戻すと背景の一部が不透明になる。ほかの画素は変わらない")
    func eraseAndRestore() throws {
        let subjects = try StickerSubjectsTests.twoSubjects()
        var editor = StickerMaskEditor(subjects: subjects)
        editor.apply(Self.stroke(.erase, at: CGPoint(x: 7, y: 7)))
        #expect(editor.mask[6, 6] == 0)
        #expect(editor.mask[2, 2] == 255)
        #expect(editor.mask[25, 15] == 255)
        editor.apply(Self.stroke(.restore, at: CGPoint(x: 35, y: 5)))
        #expect(editor.mask[34, 4] == 255)
        #expect(editor.mask[15, 25] == 0)
        #expect(editor.strokes.count == 2)
    }

    @Test("同じところを消してから戻すと不透明、戻してから消すと透明（描いた順に重ねる）")
    func strokeOrder() throws {
        let subjects = try StickerSubjectsTests.twoSubjects()
        let point = CGPoint(x: 16, y: 6)
        var eraseFirst = StickerMaskEditor(subjects: subjects)
        eraseFirst.apply(Self.stroke(.erase, at: point))
        eraseFirst.apply(Self.stroke(.restore, at: point))
        #expect(eraseFirst.mask[15, 5] == 255)
        var restoreFirst = StickerMaskEditor(subjects: subjects)
        restoreFirst.apply(Self.stroke(.restore, at: point))
        restoreFirst.apply(Self.stroke(.erase, at: point))
        #expect(restoreFirst.mask[15, 5] == 0)
    }

    @Test("元に戻すと 1 手前のマスクに、やり直すと戻す前のマスクになる")
    func undoRedo() throws {
        var editor = StickerMaskEditor(subjects: try StickerSubjectsTests.twoSubjects())
        let initial = editor.mask
        editor.apply(Self.stroke(.erase, at: CGPoint(x: 7, y: 7)))
        let erased = editor.mask
        #expect(erased != initial)
        editor.undo()
        #expect(editor.mask == initial)
        #expect(editor.strokes.isEmpty)
        #expect(!editor.canUndo)
        #expect(editor.canRedo)
        editor.redo()
        #expect(editor.mask == erased)
        #expect(editor.canUndo)
        #expect(!editor.canRedo)
    }

    @Test("新しく描くと、やり直せる手は消える")
    func newStrokeClearsRedo() throws {
        var editor = StickerMaskEditor(subjects: try StickerSubjectsTests.twoSubjects())
        editor.apply(Self.stroke(.erase, at: CGPoint(x: 7, y: 7)))
        editor.undo()
        editor.apply(Self.stroke(.erase, at: CGPoint(x: 25, y: 15)))
        #expect(!editor.canRedo)
        #expect(editor.mask[6, 6] == 255)
        #expect(editor.mask[24, 14] == 0)
    }

    @Test("被写体を選び直すと下のマスクが替わり、筆跡は残る。選び直しも元に戻せる")
    func reselect() throws {
        let subjects = try StickerSubjectsTests.twoSubjects()
        var editor = StickerMaskEditor(subjects: subjects)
        editor.apply(Self.stroke(.erase, at: CGPoint(x: 7, y: 7)))
        editor.select(.subjects([0]))
        #expect(editor.selection == .subjects([0]))
        #expect(editor.mask[25, 15] == 0)
        #expect(editor.mask[6, 6] == 0)
        #expect(editor.mask[3, 3] == 255)
        editor.undo()
        #expect(editor.selection == .all)
        #expect(editor.mask[25, 15] == 255)
        #expect(editor.mask[6, 6] == 0)
        editor.redo()
        #expect(editor.selection == .subjects([0]))
        #expect(editor.mask[25, 15] == 0)
    }

    @Test("同じ被写体を選び直す・点の無い筆跡は、手に数えない")
    func ignoresNoOps() throws {
        var editor = StickerMaskEditor(subjects: try StickerSubjectsTests.twoSubjects())
        editor.select(.all)
        editor.apply(StickerBrushStroke(mode: .erase, points: [], diameter: 10, softness: 0))
        editor.clearStrokes()
        #expect(!editor.canUndo)
    }

    @Test("筆跡をすべて消すと自動の切り抜きに戻り、元に戻すと筆跡も戻る")
    func clearStrokes() throws {
        let subjects = try StickerSubjectsTests.twoSubjects()
        var editor = StickerMaskEditor(subjects: subjects)
        editor.apply(Self.stroke(.erase, at: CGPoint(x: 7, y: 7)))
        editor.apply(Self.stroke(.restore, at: CGPoint(x: 35, y: 5)))
        let edited = editor.mask
        editor.clearStrokes()
        #expect(editor.mask == subjects.mask(for: .all))
        #expect(editor.strokes.isEmpty)
        editor.undo()
        #expect(editor.mask == edited)
        #expect(editor.strokes.count == 2)
        editor.redo()
        #expect(editor.mask == subjects.mask(for: .all))
    }

    @Test("筆跡が多くても、元に戻すたびに、その手まで描き直したマスクと同じになる（途中の結果の控えを使っても変わらない）")
    func undoManyStrokes() throws {
        var editor = StickerMaskEditor(subjects: try StickerSubjectsTests.twoSubjects())
        var history = [editor.mask]
        let count = StickerMaskEditor.checkpointInterval * (StickerMaskEditor.maximumCheckpoints + 2) + 3
        for index in 0..<count {
            let mode: StickerBrushMode = index.isMultiple(of: 3) ? .restore : .erase
            let point = CGPoint(x: CGFloat((index * 7) % 40), y: CGFloat((index * 11) % 30))
            let points = [point, CGPoint(x: point.x + 5, y: point.y + 3)]
            editor.apply(StickerBrushStroke(mode: mode, points: points, diameter: 5, softness: 0.5))
            history.append(editor.mask)
        }
        for expected in history.reversed().dropFirst() {
            editor.undo()
            #expect(editor.mask == expected)
        }
        #expect(!editor.canUndo)
        for _ in 0..<count {
            editor.redo()
        }
        #expect(editor.mask == history.last)
    }

    @Test("描いている途中の筆跡を重ねて見せても、今のマスクは変わらない")
    func preview() throws {
        var editor = StickerMaskEditor(subjects: try StickerSubjectsTests.twoSubjects())
        let stroke = Self.stroke(.erase, at: CGPoint(x: 7, y: 7))
        let coverage = StickerStrokeCoverage(stroke: stroke, width: editor.width, height: editor.height)
        let preview = editor.previewMask(with: coverage, mode: .erase)
        #expect(preview[6, 6] == 0)
        #expect(editor.mask[6, 6] == 255)
        editor.apply(stroke)
        #expect(editor.mask == preview)
    }

    @Test("被写体が無い写真では、すべて透明から始め、戻すのブラシで塗れる。被写体は選べない")
    func withoutSubjects() {
        var editor = StickerMaskEditor(width: 20, height: 10)
        #expect(editor.subjects == nil)
        #expect(editor.mask.bounds(threshold: 1) == nil)
        editor.select(.subjects([0]))
        #expect(!editor.canUndo)
        editor.apply(Self.stroke(.restore, at: CGPoint(x: 10, y: 5)))
        #expect(editor.mask[9, 4] == 255)
        #expect(editor.mask[0, 0] == 0)
    }
}

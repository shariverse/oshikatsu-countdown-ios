//
//  StickerSubjectsTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

struct StickerSubjectsTests {
    /// 左の被写体（x 2〜11・y 2〜11）と右の被写体（x 20〜29・y 10〜19）。
    static let left = StickerPixelBounds(minX: 2, minY: 2, maxX: 12, maxY: 12)
    static let right = StickerPixelBounds(minX: 20, minY: 10, maxX: 30, maxY: 20)

    static func twoSubjects() throws -> StickerSubjects {
        try #require(StickerSubjects(masks: [
            StickerFixtures.mask(width: 40, height: 30, opaque: left),
            StickerFixtures.mask(width: 40, height: 30, opaque: right)
        ]))
    }

    @Test("不透明な画素の無いマスクは被写体に数えない。1 つも残らない・大きさがそろわなければ作らない")
    func dropsEmptyMasks() throws {
        let subject = StickerFixtures.mask(width: 10, height: 10, opaque: StickerPixelBounds(minX: 1, minY: 1, maxX: 3, maxY: 3))
        let subjects = try #require(StickerSubjects(masks: [StickerMask(width: 10, height: 10), subject]))
        #expect(subjects.count == 1)
        #expect(subjects.masks == [subject])
        #expect(StickerSubjects(masks: [StickerMask(width: 10, height: 10)]) == nil)
        #expect(StickerSubjects(masks: []) == nil)
        #expect(StickerSubjects(masks: [subject, StickerFixtures.mask(width: 9, height: 10, opaque: Self.left)]) == nil)
    }

    @Test("すべての被写体を選ぶと合わせたマスク、番号で選ぶとその被写体だけ、何も選ばなければ空")
    func maskForSelection() throws {
        let subjects = try Self.twoSubjects()
        let all = subjects.mask(for: .all)
        #expect(all.bounds(threshold: 1) == Self.left.union(Self.right))
        #expect(all[5, 5] == 255 && all[25, 15] == 255 && all[15, 5] == 0)
        #expect(subjects.mask(for: .subjects([1])).bounds(threshold: 1) == Self.right)
        #expect(subjects.mask(for: .subjects([])).bounds(threshold: 1) == nil)
        #expect(subjects.mask(for: .subjects([0, 7])).bounds(threshold: 1) == Self.left)
    }

    @Test("タップした点の被写体を選ぶ。被写体の外なら nil")
    func subjectAtPoint() throws {
        let subjects = try Self.twoSubjects()
        #expect(subjects.subject(at: CGPoint(x: 5.5, y: 5.5)) == 0)
        #expect(subjects.subject(at: CGPoint(x: 25, y: 15)) == 1)
        #expect(subjects.subject(at: CGPoint(x: 15, y: 15)) == nil)
        #expect(subjects.subject(at: CGPoint(x: -5, y: 5)) == nil)
        #expect(subjects.subject(at: CGPoint(x: CGFloat.nan, y: 5)) == nil)
        #expect(subjects.subject(at: CGPoint(x: 1e300, y: 5)) == nil)
        #expect(subjects.subject(at: CGPoint(x: 5, y: -1e300), tolerance: 3) == nil)
    }

    @Test("許す幅がとても大きい・無限でも、画像の中だけを探して返る")
    func hugeTolerance() throws {
        let subjects = try Self.twoSubjects()
        // (15, 25) からは、右の被写体の左下の角 (20, 19) がいちばん近い
        #expect(subjects.subject(at: CGPoint(x: 15, y: 25), tolerance: 1e12) == 1)
        #expect(subjects.subject(at: CGPoint(x: 15, y: 25), tolerance: .infinity) == nil)
        #expect(subjects.subject(at: CGPoint(x: -30, y: 5), tolerance: 1e12) == 0)
    }

    @Test("被写体の少し外をタップしても、許す幅の中ならいちばん近い被写体を選ぶ")
    func subjectNearPoint() throws {
        let subjects = try Self.twoSubjects()
        // 左の被写体の右の端（x 11）から 3 画素、右の被写体の左の端（x 20）から 6 画素
        let point = CGPoint(x: 14.5, y: 11.5)
        #expect(subjects.subject(at: point) == nil)
        #expect(subjects.subject(at: point, tolerance: 2) == nil)
        #expect(subjects.subject(at: point, tolerance: 3) == 0)
        #expect(subjects.subject(at: CGPoint(x: 17.5, y: 12.5), tolerance: 10) == 1)
    }

    @Test("被写体が重なるところでは、より不透明な被写体を選ぶ。半分より薄いところは被写体に数えない")
    func overlappingSubjects() throws {
        let bounds = StickerPixelBounds(minX: 0, minY: 0, maxX: 10, maxY: 10)
        let subjects = try #require(StickerSubjects(masks: [
            StickerFixtures.mask(width: 10, height: 10, opaque: bounds, level: 150),
            StickerFixtures.mask(width: 10, height: 10, opaque: bounds, level: 240),
            StickerFixtures.mask(width: 10, height: 10, opaque: bounds, level: 127)
        ]))
        #expect(subjects.subject(at: CGPoint(x: 3, y: 3)) == 1)
        let faint = try #require(StickerSubjects(masks: [StickerFixtures.mask(width: 10, height: 10, opaque: bounds, level: 127)]))
        #expect(faint.subject(at: CGPoint(x: 3, y: 3)) == nil)
    }

    @Test("被写体を選ぶ・外すと、選んでいる番号が変わり、すべてを選んだら「すべて」になる")
    func toggling() {
        let all = StickerSubjectSelection.all
        #expect(all.contains(0) && all.contains(5))
        let onlySecond = all.toggling(0, count: 2)
        #expect(onlySecond == .subjects([1]))
        #expect(!onlySecond.contains(0))
        #expect(onlySecond.toggling(0, count: 2) == .all)
        #expect(onlySecond.toggling(1, count: 2) == .subjects([]))
        #expect(onlySecond.toggling(5, count: 2) == .subjects([1]))
        #expect(StickerSubjectSelection.subjects([0, 9]).toggling(1, count: 2) == .all)
    }
}

//
//  StickerSubjectDetectionTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

struct StickerSubjectDetectionTests {
    private static let image = StickerFixtures.image(width: 200, height: 100)

    @Test("偽物は、左寄りの大きい被写体と右寄りの小さい被写体を返す")
    func fixedSubjects() throws {
        guard case .found(let subjects) = FixedStickerSubjectDetector().detectSubjects(in: Self.image) else {
            Issue.record("被写体が見つからない")
            return
        }
        #expect(subjects.count == 2)
        #expect(subjects.width == 200)
        #expect(subjects.height == 100)
        #expect(subjects.subject(at: CGPoint(x: 64, y: 50)) == 0)
        #expect(subjects.subject(at: CGPoint(x: 150, y: 56)) == 1)
        #expect(subjects.subject(at: CGPoint(x: 2, y: 2)) == nil)
        let left = try #require(subjects.masks[0].bounds(threshold: 1))
        let right = try #require(subjects.masks[1].bounds(threshold: 1))
        #expect(left.width > right.width)
        #expect(left.maxX <= right.minX)
    }

    @Test("偽物は、被写体なし・失敗も返せる。小さすぎる画像では被写体なし")
    func fixedOutcomes() {
        #expect(FixedStickerSubjectDetector(outcome: .noSubject).detectSubjects(in: Self.image) == .noSubject)
        #expect(FixedStickerSubjectDetector(outcome: .failure).detectSubjects(in: Self.image) == .failed(.vision(code: 9)))
        #expect(FixedStickerSubjectDetector().detectSubjects(in: StickerFixtures.image(width: 1, height: 1)) == .noSubject)
    }

    @Test("UI テストの引数があればその結果の偽物、Simulator なら被写体が 2 つの偽物、端末では Vision を使う")
    func forLaunch() {
        let test = StickerSubjectDetection.forLaunch(testOutcome: .failure, isSimulator: false) as? FixedStickerSubjectDetector
        #expect(test?.outcome == .failure)
        let simulator = StickerSubjectDetection.forLaunch(testOutcome: nil, isSimulator: true) as? FixedStickerSubjectDetector
        #expect(simulator?.outcome == .subjects)
        #expect(StickerSubjectDetection.forLaunch(testOutcome: nil, isSimulator: false) is VisionStickerSubjectDetector)
    }

    @Test("偽物を使う引数は、メモリ上のストアのときだけ効き、続く値で結果を選ぶ（知らない値なら被写体が見つかる）")
    func launchArguments() {
        let inMemory = LaunchOptions.inMemoryStoreArgument
        let argument = LaunchOptions.testStickerCutoutArgument
        #expect(LaunchOptions.testStickerCutoutOutcome(arguments: [argument]) == nil)
        #expect(LaunchOptions.testStickerCutoutOutcome(arguments: [inMemory]) == nil)
        #expect(LaunchOptions.testStickerCutoutOutcome(arguments: [inMemory, argument]) == .subjects)
        #expect(LaunchOptions.testStickerCutoutOutcome(arguments: [inMemory, argument, "noSubject"]) == .noSubject)
        #expect(LaunchOptions.testStickerCutoutOutcome(arguments: [inMemory, argument, "failure"]) == .failure)
        #expect(LaunchOptions.testStickerCutoutOutcome(arguments: [inMemory, argument, "-plusUnlocked"]) == .subjects)
    }
}

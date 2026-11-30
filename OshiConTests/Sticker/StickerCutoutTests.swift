//
//  StickerCutoutTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

struct StickerCutoutTests {
    /// 決まった結果を返す、被写体の探し方（大きさの合わないマスクを返すこともできる）。
    private struct StubDetector: StickerSubjectDetecting {
        var result: @Sendable (CGImage) -> StickerDetectionResult

        func detectSubjects(in image: CGImage) -> StickerDetectionResult {
            result(image)
        }
    }

    @Test("大きい写真は、長い辺を作業用の上限まで縮めて読む")
    func shrinksLargePhoto() async throws {
        let data = PhotoFixtures.imageData(width: 600, height: 400)
        let detector = FixedStickerSubjectDetector()
        let source = try #require(await StickerCutout.prepare(data: data, detector: detector, maxWorkingPixelLength: 150))
        #expect(source.image.width == 150)
        #expect(source.image.height == 100)
    }

    @Test("小さい写真は拡大しない")
    func keepsSmallPhoto() async throws {
        let data = PhotoFixtures.imageData(width: 90, height: 60)
        let source = try #require(await StickerCutout.prepare(data: data, detector: FixedStickerSubjectDetector()))
        #expect(source.image.width == 90)
        #expect(source.image.height == 60)
    }

    @Test("写真の向き（EXIF）を画素に反映してから被写体を探す")
    func appliesOrientation() async throws {
        // Orientation 6 は右に 90° 回して表示する写真。保存した画素の左下（青）が、見たときの左上に来る
        let data = PhotoFixtures.quadrantImageData(width: 80, height: 40, type: .jpeg, orientation: 6)
        let source = try #require(await StickerCutout.prepare(data: data, detector: FixedStickerSubjectDetector()))
        #expect(source.image.width == 40)
        #expect(source.image.height == 80)
        let pixels = StickerFixtures.pixels(of: source.image)
        let blue = PhotoFixtures.Quadrant.bottomLeft.rgb.map { UInt8($0) }
        #expect(pixels.isOpaque(x: 5, y: 5, blue, tolerance: 48))
        guard case .found(let subjects) = source.detection else {
            Issue.record("被写体が見つかっていない")
            return
        }
        #expect(subjects.width == 40)
        #expect(subjects.height == 80)
    }

    @Test("読めないデータは扱わない")
    func rejectsUnreadable() async {
        #expect(await StickerCutout.prepare(data: Data("broken".utf8), detector: FixedStickerSubjectDetector()) == nil)
        #expect(await StickerCutout.prepare(data: Data(), detector: FixedStickerSubjectDetector()) == nil)
    }

    @Test("被写体が見つかれば、すべての被写体を選んだマスクから手直しを始める")
    func startsFromSubjects() async throws {
        let data = PhotoFixtures.imageData(width: 100, height: 80)
        let source = try #require(await StickerCutout.prepare(data: data, detector: FixedStickerSubjectDetector()))
        let subjects = try #require(FixedStickerSubjectDetector.subjects(width: 100, height: 80))
        #expect(source.detection == .found(subjects))
        let editor = source.makeEditor()
        #expect(editor.subjects == subjects)
        #expect(editor.mask == subjects.mask(for: .all))
    }

    @Test("被写体が見つからない・探せないときは、その結果を返し、すべて透明から手直しを始める", arguments: [
        (FixedStickerSubjectDetector.Outcome.noSubject, StickerDetectionResult.noSubject),
        (.failure, .failed(.vision(code: 9)))
    ])
    func noSubject(outcome: FixedStickerSubjectDetector.Outcome, expected: StickerDetectionResult) async throws {
        let data = PhotoFixtures.imageData(width: 100, height: 80)
        let source = try #require(await StickerCutout.prepare(data: data, detector: FixedStickerSubjectDetector(outcome: outcome)))
        #expect(source.detection == expected)
        let editor = source.makeEditor()
        #expect(editor.subjects == nil)
        #expect(editor.width == 100)
        #expect(editor.mask.bounds(threshold: 1) == nil)
    }

    @Test("写真と大きさの合わないマスクが返ってきたら、探せなかったことにする")
    func rejectsMismatchedMask() async throws {
        let detector = StubDetector { image in
            let wider = StickerMask(width: image.width + 1, height: image.height, fill: 255)
            return StickerSubjects(masks: [wider]).map(StickerDetectionResult.found) ?? .noSubject
        }
        let source = try #require(await StickerCutout.prepare(data: PhotoFixtures.imageData(width: 50, height: 50), detector: detector))
        #expect(source.detection == .failed(.unexpectedMask))
    }

    @Test("写真を読み、被写体を手直しし、透過の PNG に書き出せる")
    func endToEnd() async throws {
        let data = PhotoFixtures.imageData(width: 200, height: 160)
        let source = try #require(await StickerCutout.prepare(data: data, detector: FixedStickerSubjectDetector()))
        var editor = source.makeEditor()
        // 右の小さい被写体だけにし、その中心を消す
        editor.select(.subjects([1]))
        editor.apply(StickerBrushStroke(mode: .erase, points: [CGPoint(x: 150, y: 90)], diameter: 10, softness: 0.3))
        let options = StickerExportOptions(outline: .standard)
        let export = try #require(await StickerRenderer.export(image: source.image, mask: editor.mask, options: options))
        let pixels = StickerFixtures.pixels(of: export.image)
        #expect(pixels.alpha(x: 0, y: 0) == 0)
        #expect(pixels.alpha(x: export.image.width / 2, y: export.image.height / 2) == 0)
        #expect(export.image.width < 100)
    }
}

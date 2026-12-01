//
//  StickerMakerFlowTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

struct StickerMakerFlowTests {
    private static let image = StickerFixtures.image(width: 200, height: 100)

    @Test("被写体が 1 つなら手直し、複数なら選ぶ、見つからない・探せないなら切り抜けなかった")
    func phaseAfterDetection() throws {
        let bounds = StickerPixelBounds(minX: 1, minY: 1, maxX: 4, maxY: 4)
        let one = try #require(StickerSubjects(masks: [StickerFixtures.mask(width: 10, height: 10, opaque: bounds)]))
        #expect(StickerMakerFlow.phase(after: .found(one)) == .editing)
        let two = try #require(FixedStickerSubjectDetector.subjects(width: 200, height: 100))
        #expect(StickerMakerFlow.phase(after: .found(two)) == .selecting)
        #expect(StickerMakerFlow.phase(after: .noSubject) == .failed)
        #expect(StickerMakerFlow.phase(after: .failed(.vision(code: 9))) == .failed)
    }

    @Test("手順の番号は、切り抜く（選ぶ・切り抜けなかったも）1、手直し 2、仕上げ 3")
    func steps() {
        #expect(StickerMakerFlow.Phase.detecting.step == 1)
        #expect(StickerMakerFlow.Phase.selecting.step == 1)
        #expect(StickerMakerFlow.Phase.failed.step == 1)
        #expect(StickerMakerFlow.Phase.editing.step == 2)
        #expect(StickerMakerFlow.Phase.finishing.step == 3)
    }

    @Test("ブラシの太さは画面の pt を範囲に収め、今の拡大の画素 1 つの pt で割って画素にする")
    func brushPixelDiameter() {
        #expect(StickerMakerFlow.brushPixelDiameter(24, pointsPerPixel: 0.5) == 48)
        #expect(StickerMakerFlow.brushPixelDiameter(200, pointsPerPixel: 1) == StickerMakerFlow.brushDiameterRange.upperBound)
        #expect(StickerMakerFlow.brushPixelDiameter(1, pointsPerPixel: 1) == StickerMakerFlow.brushDiameterRange.lowerBound)
        #expect(StickerMakerFlow.brushPixelDiameter(.nan, pointsPerPixel: 2) == StickerMakerFlow.defaultBrushDiameter / 2)
        #expect(StickerMakerFlow.brushPixelDiameter(24, pointsPerPixel: 0) == 24)
    }

    @Test("拡大は 1〜8 倍に収める")
    func zoomIsClamped() {
        #expect(StickerMakerFlow.zoom(0.5) == 1)
        #expect(StickerMakerFlow.zoom(3) == 3)
        #expect(StickerMakerFlow.zoom(20) == 8)
        #expect(StickerMakerFlow.zoom(.infinity) == 1)
    }

    @Test("写真は倍率 1 で枠に収めて中央に置き、拡大と移動を足す。離れすぎる移動は収める")
    func imageRect() {
        let imageSize = CGSize(width: 2_000, height: 1_000)
        let view = CGSize(width: 400, height: 400)
        let fitted = StickerMakerFlow.imageRect(imageSize: imageSize, viewSize: view, zoom: 1, pan: .zero)
        #expect(fitted == CGRect(x: 0, y: 100, width: 400, height: 200))
        let zoomed = StickerMakerFlow.imageRect(imageSize: imageSize, viewSize: view, zoom: 2, pan: CGSize(width: 50, height: -30))
        #expect(abs(zoomed.minX + 150) < 1e-6 && abs(zoomed.minY + 30) < 1e-6)
        #expect(abs(zoomed.width - 800) < 1e-6 && abs(zoomed.height - 400) < 1e-6)
        let far = StickerMakerFlow.imageRect(imageSize: imageSize, viewSize: view, zoom: 2, pan: CGSize(width: 10_000, height: 0))
        // 写真の半分（400pt）と、はみ出している分（200pt）までは動かせる
        #expect(abs(far.minX - 400) < 1e-6)
        #expect(StickerMakerFlow.imageRect(imageSize: .zero, viewSize: view, zoom: 1, pan: .zero) == .zero)
    }

    @Test("枠の点を写真の画素にする")
    func pixelPoint() {
        let rect = CGRect(x: 0, y: 100, width: 400, height: 200)
        let point = StickerMakerFlow.pixelPoint(CGPoint(x: 200, y: 200), imageRect: rect, imageSize: CGSize(width: 2_000, height: 1_000))
        #expect(point == CGPoint(x: 1_000, y: 500))
        #expect(StickerMakerFlow.pixelPoint(.zero, imageRect: .zero, imageSize: CGSize(width: 10, height: 10)) == .zero)
    }

    @Test("選んだ被写体の数は、すべてなら被写体の数、番号なら範囲の中の数")
    func selectedCount() {
        #expect(StickerMakerFlow.selectedCount(.all, subjectCount: 2) == 2)
        #expect(StickerMakerFlow.selectedCount(.subjects([1, 5]), subjectCount: 2) == 1)
        #expect(StickerMakerFlow.selectedCount(.subjects([]), subjectCount: 2) == 0)
    }

    @Test("書き出しで被写体に数える画素が無いマスクでは、仕上げに進めない")
    func hasSubjectPixels() {
        #expect(!StickerMakerFlow.hasSubjectPixels(StickerMask(width: 10, height: 10)))
        #expect(!StickerMakerFlow.hasSubjectPixels(StickerMask(width: 10, height: 10, fill: StickerRenderer.boundsThreshold - 1)))
        #expect(StickerMakerFlow.hasSubjectPixels(StickerMask(width: 10, height: 10, fill: StickerRenderer.boundsThreshold)))
    }
}

@MainActor
struct StickerMakerModelTests {
    private static let photo = PhotoCropPreviewImage.pngData() ?? Data()

    @Test("偽物の被写体が 2 つなら選ぶ手順にし、選んで手直しに進むと、選んだ被写体の形から始める")
    func selectAndEdit() async throws {
        let model = StickerMakerModel(detector: FixedStickerSubjectDetector())
        await model.load(data: Self.photo)
        #expect(model.phase == .selecting)
        #expect(model.subjects?.count == 2)
        #expect(model.subjectMaskImages.count == 2)
        #expect(model.selectedCount == 2)
        model.toggleSubject(0)
        #expect(model.selectedCount == 1)
        model.startEditing()
        #expect(model.phase == .editing)
        #expect(model.brushMode == .erase)
        let editor = try #require(model.editor)
        let subjects = try #require(model.subjects)
        #expect(editor.mask == subjects.mask(for: .subjects([1])))
        #expect(model.canFinish)
        #expect(model.maskImage != nil)
    }

    @Test("見つからないときは切り抜けなかった手順にし、ブラシで塗って作ると、すべて透明から戻すのブラシで始める")
    func brushOnly() async throws {
        let model = StickerMakerModel(detector: FixedStickerSubjectDetector(outcome: .noSubject))
        await model.load(data: Self.photo)
        #expect(model.phase == .failed)
        #expect(model.photo != nil)
        model.startBrushOnly()
        #expect(model.phase == .editing)
        #expect(model.brushMode == .restore)
        #expect(!model.canFinish)
        let source = try #require(model.source)
        let center = CGPoint(x: source.image.width / 2, y: source.image.height / 2)
        model.beginStroke(at: center, pixelDiameter: 60)
        model.continueStroke(to: CGPoint(x: center.x + 40, y: center.y))
        model.endStroke()
        #expect(model.canFinish)
        model.undo()
        #expect(!model.canFinish)
        model.redo()
        #expect(model.canFinish)
    }

    @Test("2 本指の操作を始めて塗るのをやめると、途中の筆跡を足さない")
    func cancelStroke() async throws {
        let model = StickerMakerModel(detector: FixedStickerSubjectDetector(outcome: .noSubject))
        await model.load(data: Self.photo)
        model.startBrushOnly()
        model.beginStroke(at: CGPoint(x: 100, y: 100), pixelDiameter: 40)
        model.cancelStroke()
        model.endStroke()
        #expect(!model.canFinish)
        #expect(!(model.editor?.canUndo ?? true))
    }

    @Test("仕上げに進むとふちなしで書き出し、保存すると選んだ白いふち・影の既定で棚に入る")
    func finishAndSave() async throws {
        let store = AppearanceStore(
            defaults: try AppearanceFixtures.makeDefaults(),
            photos: OshiPhotoLibrary(directory: PhotoFixtures.temporaryDirectory()),
            stickers: StickerLibrary(directory: PhotoFixtures.temporaryDirectory())
        )
        let model = StickerMakerModel(detector: FixedStickerSubjectDetector())
        await model.load(data: Self.photo)
        model.startEditing()
        await model.finish()
        #expect(model.phase == .finishing)
        let export = try #require(model.export)
        let outlined = try #require(model.outlinedImage)
        #expect(outlined.width == export.image.width)
        model.hasShadow = false
        let sticker = try #require(try await model.save(to: store))
        #expect(sticker.hasOutline)
        #expect(!sticker.hasShadow)
        #expect(store.stickerShelf == [sticker])
        model.backToEditing()
        #expect(model.phase == .editing)
    }

    @Test("読めない写真は、切り抜けなかった手順にする（ブラシでも作れない）")
    func unreadablePhoto() async {
        let model = StickerMakerModel(detector: FixedStickerSubjectDetector())
        await model.load(data: Data("not an image".utf8))
        #expect(model.phase == .failed)
        #expect(model.source == nil)
        model.startBrushOnly()
        #expect(model.phase == .failed)
    }
}

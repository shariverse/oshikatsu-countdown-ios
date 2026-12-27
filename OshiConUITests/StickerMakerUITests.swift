//
//  StickerMakerUITests.swift
//  OshiConUITests
//

import XCTest

/// ステッカーを作る画面（切り抜く → 手直し → 仕上げ）の導線。起動と操作は `AppearanceUITestCase`。
///
/// - `PhotosPicker` は操作できないので、`-useTestPhoto` で生成した画像を選ぶ（「作る」を押すとすぐ作る画面を開く）
/// - Simulator では Vision が動かないので、`-useTestStickerCutout` の偽物で切り抜く（被写体が 2 つ。続けて `noSubject`・`failure`）
/// - 「作る」は、着せ替えの画面の「ステッカー」のタブの棚から開く
final class StickerMakerUITests: AppearanceUITestCase {
    @MainActor
    private func launch(cutout: [String] = []) -> XCUIApplication {
        let app = launchSettings(arguments: ["-seedSampleData", "-plusUnlocked", "-useTestStickerCutout"] + cutout)
        openAppearance(in: app)
        selectEditorTab("sticker", in: app)
        return app
    }

    @MainActor
    private func openMaker(in app: XCUIApplication) {
        let make = app.buttons["stickerShelf.make"]
        XCTAssertTrue(make.waitForExistence(timeout: 5))
        reveal(make, in: app)
        make.tap()
        XCTAssertTrue(app.buttons["stickerMaker.cancel"].waitForExistence(timeout: 5))
    }

    /// タブの置いた枚数が `summary` になるまで待つ。
    @MainActor
    private func waitForPlacedSummary(_ summary: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let label = app.staticTexts["stickerShelf.placedCount"]
        XCTAssertTrue(label.waitForExistence(timeout: 10), file: file, line: line)
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", summary), object: label)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 5), .completed, label.label, file: file, line: line)
    }

    /// 手順の読み上げの値（`切り抜く`・`手直し`・`仕上げ`）が `title` になるまで待つ。
    @MainActor
    private func waitForStep(_ title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let steps = app.descendants(matching: .any)["stickerMaker.steps"]
        XCTAssertTrue(steps.waitForExistence(timeout: 5), file: file, line: line)
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", title), object: steps)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 10), .completed, "\(steps.value ?? "")", file: file, line: line)
    }

    /// 手直しの面を、1 本指でなぞる。
    @MainActor
    private func paint(in app: XCUIApplication) {
        let canvas = app.descendants(matching: .any)["stickerMaker.canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.55)))
    }

    /// 被写体が 2 つ: 選ぶ → 手直し → 仕上げ → 「保存して置く」で、置く画面に足した状態で開く。
    @MainActor
    func testMakeFromTwoSubjectsAndPlace() throws {
        let app = launch()
        let top = safeAreaTop(in: app)
        openMaker(in: app)
        waitForStep("切り抜く", in: app)

        // 2 つ見つかり、はじめはすべて選んでいる。1 つ外すと「1 つで作る」
        let subjects = app.buttons.matching(identifier: "stickerMaker.subject")
        XCTAssertTrue(subjects.element(boundBy: 1).waitForExistence(timeout: 10))
        XCTAssertEqual(subjects.count, 2)
        XCTAssertTrue(subjects.element(boundBy: 0).isSelected)
        let makeSelected = app.buttons["stickerMaker.makeSelected"]
        XCTAssertEqual(makeSelected.label, "2 つで作る")
        subjects.element(boundBy: 0).tap()
        XCTAssertEqual(makeSelected.label, "1 つで作る")
        app.buttons["stickerMaker.selectAll"].tap()
        XCTAssertEqual(makeSelected.label, "2 つで作る")
        makeSelected.tap()

        // 手直し: 消すブラシで塗ると取り消せる。戻すにすると元の写真の切り替えが出る
        waitForStep("手直し", in: app)
        XCTAssertTrue(app.buttons["stickerMaker.erase"].isSelected)
        XCTAssertFalse(app.buttons["stickerMaker.undo"].isEnabled)
        paint(in: app)
        XCTAssertTrue(app.buttons["stickerMaker.undo"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["stickerMaker.undo"].isEnabled)
        app.buttons["stickerMaker.undo"].tap()
        XCTAssertTrue(app.buttons["stickerMaker.redo"].isEnabled)
        app.buttons["stickerMaker.restore"].tap()
        XCTAssertTrue(app.switches["stickerMaker.showsOriginal"].waitForExistence(timeout: 2))
        app.buttons["stickerMaker.next"].tap()

        // 仕上げ: 白いふちと影は既定で ON。影を OFF にして「保存して置く」
        waitForStep("仕上げ", in: app)
        let outline = app.switches["stickerMaker.outline"]
        XCTAssertTrue(outline.waitForExistence(timeout: 5))
        XCTAssertEqual(outline.value as? String, "1")
        let shadow = app.switches["stickerMaker.shadow"]
        XCTAssertEqual(shadow.value as? String, "1")
        shadow.setSwitch(to: "0")
        app.buttons["stickerMaker.saveAndPlace"].tap()

        // 置く画面に、作ったステッカーを足した状態で開く（影は OFF のまま）
        XCTAssertTrue(app.buttons["stickerPlacement.done"].waitForExistence(timeout: 10))
        assertStickerPlacementControls(below: top, in: app)
        let count = app.staticTexts["stickerPlacement.count"]
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertTrue(count.label.hasPrefix("置いたステッカー 1 枚"), count.label)
        XCTAssertEqual(app.switches["stickerPlacement.shadow"].value as? String, "0")
        app.buttons["stickerPlacement.done"].tap()
        waitForPlacedSummary("ホーム 1 / 10 · 予定の詳細 0 / 10", in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "stickerShelf.item").count, 1)
    }

    /// 被写体が見つからない: 切り抜けなかった画面から、ブラシで塗って作り、「保存して一覧に足すだけ」で棚に入れる。
    @MainActor
    func testBrushOnlyWhenNoSubject() throws {
        let app = launch(cutout: ["noSubject"])
        openMaker(in: app)
        XCTAssertTrue(app.staticTexts["stickerMaker.failed"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["stickerMaker.next"].isEnabled)
        app.buttons["stickerMaker.brushOnly"].tap()

        // 何も無い所から始めるので、塗るまで次へ進めない
        waitForStep("手直し", in: app)
        XCTAssertTrue(app.buttons["stickerMaker.restore"].isSelected)
        XCTAssertFalse(app.buttons["stickerMaker.next"].isEnabled)
        paint(in: app)
        let next = app.buttons["stickerMaker.next"]
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: next)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 5), .completed)
        next.tap()
        waitForStep("仕上げ", in: app)
        app.buttons["stickerMaker.save"].tap()

        // 棚に入り、置き方は変わらない
        XCTAssertTrue(app.buttons.matching(identifier: "stickerShelf.item").element.waitForExistence(timeout: 10))
        waitForPlacedSummary("ホーム 0 / 10 · 予定の詳細 0 / 10", in: app)
    }

    /// 探せない（端末が対応していない）: 切り抜けなかった画面で、写真を選び直せる。「キャンセル」では何も保存しない。
    @MainActor
    func testFailureCanRepickAndCancel() throws {
        let app = launch(cutout: ["failure"])
        openMaker(in: app)
        XCTAssertTrue(app.staticTexts["stickerMaker.failed"].waitForExistence(timeout: 10))
        app.buttons["stickerMaker.repick"].tap()
        XCTAssertTrue(app.staticTexts["stickerMaker.failed"].waitForExistence(timeout: 10))
        app.buttons["stickerMaker.cancel"].tap()
        XCTAssertTrue(app.navigationBars["着せ替え"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(identifier: "stickerShelf.item").element.exists)
    }
}

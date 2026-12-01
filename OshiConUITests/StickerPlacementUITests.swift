//
//  StickerPlacementUITests.swift
//  OshiConUITests
//

import XCTest

/// ステッカーの棚（着せ替えの画面の「ステッカー」のタブの中身）と、ステッカーを置く画面の導線。
///
/// 着せ替えの画面のタブにつなぐまでは、起動引数 `-openStickerStudio` で開く棚の画面（`StickerStudioScreen`）から確かめる。
/// 棚には見本のステッカー（`-sampleStickers`。3 枚）を入れておく。地に描いたかは、ホームと予定の詳細の口（`home.appearance`・`eventDetail.appearance`）の値で確かめる。
final class StickerPlacementUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 見本の推しと予定・見本のステッカーを入れ、棚の画面を開いて起動する。
    @MainActor
    private func launch(arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-useInMemoryStore", "-seedSampleData", "-openStickerStudio", "-sampleStickers",
            "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"
        ] + arguments
        app.launchEnvironment = [
            "OSHICON_DEFAULT_hasCompletedOnboarding": "YES",
            "OSHICON_DEFAULT_showsPastEvents": "NO"
        ]
        app.launch()
        XCTAssertTrue(app.navigationBars["ステッカー"].waitForExistence(timeout: 5))
        XCTAssertTrue(shelfItems(in: app).element(boundBy: 2).waitForExistence(timeout: 5))
        return app
    }

    @MainActor
    private func shelfItems(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "stickerShelf.item")
    }

    @MainActor
    private func placedStickers(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "stickerPlacement.sticker")
    }

    /// 置く画面の枚数の読み上げ（`置いたステッカー 2 枚（10 枚まで）`）が `count` 枚になるまで待つ。
    @MainActor
    private func waitForCount(_ count: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let label = app.staticTexts["stickerPlacement.count"]
        XCTAssertTrue(label.waitForExistence(timeout: 5), file: file, line: line)
        let predicate = NSPredicate(format: "label BEGINSWITH %@", "置いたステッカー \(count) 枚")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: label)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 5), .completed, label.label, file: file, line: line)
    }

    /// 口（`identifier`）の値に `text` が入るまで待つ。
    @MainActor
    private func waitForMarker(
        _ identifier: String,
        containing text: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let marker = app.descendants(matching: .any)[identifier].firstMatch
        XCTAssertTrue(marker.waitForExistence(timeout: 5), file: file, line: line)
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", text), object: marker)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 5), .completed, marker.label, file: file, line: line)
    }

    @MainActor
    private func closeStudio(in app: XCUIApplication) {
        app.navigationBars["ステッカー"].buttons["閉じる"].tap()
        XCTAssertTrue(app.navigationBars["ステッカー"].waitForNonExistence(timeout: 5))
    }

    /// Plus: 棚のステッカーを押すと足して置く画面を開き、足す・取り消す・やり直す・動かす。「完了」でホームの地に描く。
    @MainActor
    func testPlaceStickersOnHome() throws {
        let app = launch(arguments: ["-plusUnlocked"])
        XCTAssertEqual(app.staticTexts["stickerShelf.placedCount"].label, "ホーム 0 / 10 · 予定の詳細 0 / 10")

        shelfItems(in: app).element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["stickerPlacement.done"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["stickerPlacement.tryOn"].exists)
        waitForCount(1, in: app)
        XCTAssertEqual(placedStickers(in: app).count, 1)

        // 棚から足して、取り消す・やり直す
        app.buttons.matching(identifier: "stickerPlacement.shelfItem").element(boundBy: 1).tap()
        waitForCount(2, in: app)
        app.buttons["stickerPlacement.undo"].tap()
        waitForCount(1, in: app)
        app.buttons["stickerPlacement.redo"].tap()
        waitForCount(2, in: app)

        // ドラッグで動かす
        let sticker = placedStickers(in: app).element(boundBy: 1)
        let before = sticker.frame
        let start = sticker.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: -80, dy: 120)))
        let after = placedStickers(in: app).element(boundBy: 1).frame
        XCTAssertGreaterThan(after.midY - before.midY, 60)

        // 選んだステッカーを複製・削除する
        XCTAssertTrue(app.buttons["stickerPlacement.duplicate"].waitForExistence(timeout: 2))
        app.buttons["stickerPlacement.duplicate"].tap()
        waitForCount(3, in: app)
        app.buttons["stickerPlacement.delete"].tap()
        waitForCount(2, in: app)

        app.buttons["stickerPlacement.done"].tap()
        XCTAssertTrue(app.staticTexts["stickerShelf.placedCount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["stickerShelf.placedCount"].label, "ホーム 2 / 10 · 予定の詳細 0 / 10")
        closeStudio(in: app)
        waitForMarker("home.appearance", containing: "stickers:2", in: app)
    }

    /// 1 つの画面に置けるのは 10 枚まで。いっぱいになったら案内を出す。「キャンセル」では何も保存しない。
    @MainActor
    func testLimitAndCancel() throws {
        let app = launch(arguments: ["-plusUnlocked"])
        app.buttons["stickerShelf.place"].tap()
        let shelf = app.buttons.matching(identifier: "stickerPlacement.shelfItem").element(boundBy: 0)
        XCTAssertTrue(shelf.waitForExistence(timeout: 5))
        for _ in 0..<10 {
            shelf.tap()
        }
        waitForCount(10, in: app)
        XCTAssertFalse(app.buttons["stickerPlacement.duplicate"].isEnabled)
        shelf.tap()
        XCTAssertTrue(app.descendants(matching: .any)["stickerPlacement.toast"].waitForExistence(timeout: 2))
        waitForCount(10, in: app)

        app.buttons["stickerPlacement.cancel"].tap()
        XCTAssertTrue(app.staticTexts["stickerShelf.placedCount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["stickerShelf.placedCount"].label, "ホーム 0 / 10 · 予定の詳細 0 / 10")
    }

    /// Plus でない人も置いて保存できる（「試着中」の札）。ホームの地には描かない。
    @MainActor
    func testPlaceWithoutPlusIsTryOn() throws {
        let app = launch(arguments: ["-plusLocked"])
        shelfItems(in: app).element(boundBy: 0).tap()
        XCTAssertTrue(app.descendants(matching: .any)["stickerPlacement.tryOn"].waitForExistence(timeout: 5))
        waitForCount(1, in: app)
        app.buttons["stickerPlacement.done"].tap()
        XCTAssertTrue(app.staticTexts["stickerShelf.placedCount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["stickerShelf.placedCount"].label, "ホーム 1 / 10 · 予定の詳細 0 / 10")
        closeStudio(in: app)
        waitForMarker("home.appearance", containing: "standard", in: app)
    }

    /// 上の切り替えで予定の詳細に替えて置くと、予定の詳細の地に描く（ホームには描かない）。
    @MainActor
    func testPlaceOnEventDetail() throws {
        let app = launch(arguments: ["-plusUnlocked"])
        app.buttons["stickerShelf.place"].tap()
        let target = app.buttons["stickerPlacement.target"]
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        XCTAssertEqual(target.value as? String, "ホーム · すべて")
        target.tap()
        app.buttons["予定の詳細"].firstMatch.tap()
        let switched = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "予定の詳細 · すべて"), object: target)
        XCTAssertEqual(XCTWaiter().wait(for: [switched], timeout: 5), .completed)
        app.buttons.matching(identifier: "stickerPlacement.shelfItem").element(boundBy: 0).tap()
        waitForCount(1, in: app)
        app.buttons["stickerPlacement.done"].tap()
        XCTAssertTrue(app.staticTexts["stickerShelf.placedCount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["stickerShelf.placedCount"].label, "ホーム 0 / 10 · 予定の詳細 1 / 10")

        closeStudio(in: app)
        waitForMarker("home.appearance", containing: "standard", in: app)
        let featured = app.buttons["home.featuredEvent"]
        XCTAssertTrue(featured.waitForExistence(timeout: 5))
        featured.tap()
        waitForMarker("eventDetail.appearance", containing: "stickers:1", in: app)
    }

    /// 棚からステッカーを削除すると、置いたものも消える。
    @MainActor
    func testDeleteFromShelfRemovesPlacements() throws {
        let app = launch(arguments: ["-plusUnlocked"])
        shelfItems(in: app).element(boundBy: 0).tap()
        waitForCount(1, in: app)
        app.buttons["stickerPlacement.done"].tap()
        XCTAssertTrue(app.staticTexts["stickerShelf.placedCount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["stickerShelf.placedCount"].label, "ホーム 1 / 10 · 予定の詳細 0 / 10")

        shelfItems(in: app).element(boundBy: 0).press(forDuration: 1.2)
        let delete = app.buttons["棚から削除"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        // 確認の中の「削除」は、OS の描き方によって 2 つ見つかることがあるので、先頭を押す
        let confirm = app.buttons.matching(identifier: "stickerShelf.confirmDelete").firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(shelfItems(in: app).element(boundBy: 2).waitForNonExistence(timeout: 5))
        XCTAssertEqual(shelfItems(in: app).count, 2)
        XCTAssertEqual(app.staticTexts["stickerShelf.placedCount"].label, "ホーム 0 / 10 · 予定の詳細 0 / 10")
        closeStudio(in: app)
        waitForMarker("home.appearance", containing: "standard", in: app)
    }
}

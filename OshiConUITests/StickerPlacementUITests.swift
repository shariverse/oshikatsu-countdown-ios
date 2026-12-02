//
//  StickerPlacementUITests.swift
//  OshiConUITests
//

import XCTest

/// 着せ替えの画面の「ステッカー」のタブ（棚・置いた枚数・置き方を変える）と、ステッカーを置く画面の導線。起動と操作は `AppearanceUITestCase`。
///
/// 棚には見本のステッカー（`-sampleStickers`。3 枚。`placed` を続けると、ホームと予定の詳細の共通の置き方にも置く）を入れておく。
/// 地に描いたかは、ホームと予定の詳細の口（`home.appearance`・`eventDetail.appearance`）の値で確かめる。
final class StickerPlacementUITests: AppearanceUITestCase {
    /// 見本の推しと予定・見本のステッカーを入れて起動し、着せ替えの画面の「ステッカー」のタブを開く。
    @MainActor
    private func launch(arguments: [String]) -> XCUIApplication {
        let app = launchSettings(arguments: ["-seedSampleData", "-sampleStickers"] + arguments)
        openAppearance(in: app)
        selectEditorTab("sticker", in: app)
        XCTAssertTrue(shelfItems(in: app).element(boundBy: 2).waitForExistence(timeout: 5))
        return app
    }

    /// 棚のステッカー `index` を押して、置く画面を開く。上のバーと棚が安全領域の中にあることも確かめ、安全領域の上の端を返す。
    @MainActor
    @discardableResult
    private func openPlacement(fromShelfItem index: Int, in app: XCUIApplication) -> CGFloat {
        let top = safeAreaTop(in: app)
        let item = shelfItems(in: app).element(boundBy: index)
        reveal(item, in: app)
        item.tap()
        XCTAssertTrue(app.buttons["stickerPlacement.done"].waitForExistence(timeout: 5))
        assertStickerPlacementControls(below: top, in: app)
        return top
    }

    /// 「置き方を変える」で、置く画面を開く。上のバーと棚が安全領域の中にあることも確かめ、安全領域の上の端を返す。
    @MainActor
    @discardableResult
    private func openPlacement(in app: XCUIApplication) -> CGFloat {
        let top = safeAreaTop(in: app)
        let place = app.buttons["stickerShelf.place"]
        reveal(place, in: app)
        place.tap()
        XCTAssertTrue(app.buttons["stickerPlacement.done"].waitForExistence(timeout: 5))
        assertStickerPlacementControls(below: top, in: app)
        return top
    }

    /// 置く画面を閉じて、タブの置いた枚数が `summary` になるまで待つ。
    @MainActor
    private func waitForPlacedSummary(_ summary: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let label = app.staticTexts["stickerShelf.placedCount"]
        XCTAssertTrue(label.waitForExistence(timeout: 5), file: file, line: line)
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", summary), object: label)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 5), .completed, label.label, file: file, line: line)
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

    /// Plus: 棚のステッカーを押すと足して置く画面を開き、足す・取り消す・やり直す・動かす。「完了」でホームの地に描く。
    @MainActor
    func testPlaceStickersOnHome() throws {
        let app = launch(arguments: ["-plusUnlocked"])
        waitForPlacedSummary("ホーム 0 / 10 · 予定の詳細 0 / 10", in: app)

        openPlacement(fromShelfItem: 0, in: app)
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
        waitForPlacedSummary("ホーム 2 / 10 · 予定の詳細 0 / 10", in: app)
        // 見本にも映り、ホームの地にも描く
        waitForPreview(in: app, containing: ["ステッカー 2 枚"])
        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", containing: "stickers:2", in: app)
    }

    /// 1 つの画面に置けるのは 10 枚まで。いっぱいになったら案内を出す。「キャンセル」では何も保存しない。
    @MainActor
    func testLimitAndCancel() throws {
        let app = launch(arguments: ["-plusUnlocked"])
        openPlacement(in: app)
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
        waitForPlacedSummary("ホーム 0 / 10 · 予定の詳細 0 / 10", in: app)
    }

    /// Plus でない人も置いて保存できる（「試着中」の札）。見本と全画面の試着には映り、ホームの地には描かない。
    @MainActor
    func testPlaceWithoutPlusIsTryOn() throws {
        let app = launch(arguments: ["-plusLocked"])
        openPlacement(fromShelfItem: 0, in: app)
        XCTAssertTrue(app.descendants(matching: .any)["stickerPlacement.tryOn"].waitForExistence(timeout: 5))
        waitForCount(1, in: app)
        app.buttons["stickerPlacement.done"].tap()
        waitForPlacedSummary("ホーム 1 / 10 · 予定の詳細 0 / 10", in: app)
        waitForPreview(in: app, containing: ["試着中", "ステッカー 1 枚"])

        // 全画面の試着にも映る
        let fullScreen = app.buttons["appearance.fullScreen"]
        XCTAssertTrue(fullScreen.waitForExistence(timeout: 5))
        fullScreen.tap()
        let tryOn = app.descendants(matching: .any)["appearance.tryOn.preview"].firstMatch
        XCTAssertTrue(tryOn.waitForExistence(timeout: 5))
        let shown = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS %@", "ステッカー 1 枚"), object: tryOn)
        XCTAssertEqual(XCTWaiter().wait(for: [shown], timeout: 5), .completed, "\(tryOn.value ?? "")")
        app.buttons["appearance.tryOn.close"].tap()
        XCTAssertTrue(tryOn.waitForNonExistence(timeout: 5))

        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", containing: "standard", in: app)
    }

    /// 上の切り替えで予定の詳細に替えて置くと、予定の詳細の地に描く（ホームには描かない）。
    @MainActor
    func testPlaceOnEventDetail() throws {
        let app = launch(arguments: ["-plusUnlocked"])
        let top = openPlacement(in: app)
        let target = app.buttons["stickerPlacement.target"]
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        XCTAssertEqual(target.value as? String, "ホーム · すべて")
        target.tap()
        app.buttons["予定の詳細"].firstMatch.tap()
        let switched = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "予定の詳細 · すべて"), object: target)
        XCTAssertEqual(XCTWaiter().wait(for: [switched], timeout: 5), .completed)
        // 予定の詳細では、棚が上のバーの下に移る。これも安全領域の中に出る
        assertStickerPlacementControls(below: top, in: app)
        app.buttons.matching(identifier: "stickerPlacement.shelfItem").element(boundBy: 0).tap()
        waitForCount(1, in: app)
        app.buttons["stickerPlacement.done"].tap()
        waitForPlacedSummary("ホーム 0 / 10 · 予定の詳細 1 / 10", in: app)

        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", containing: "standard", in: app)
        let featured = app.buttons["home.featuredEvent"]
        XCTAssertTrue(featured.waitForExistence(timeout: 5))
        featured.tap()
        waitForMarker("eventDetail.appearance", containing: "stickers:1", in: app)
    }

    /// 推しの帯で推しを選ぶと、その推しの置き方を開き、その推しの画面にだけ描く（共通の置き方には足さない）。
    @MainActor
    func testPlaceForSelectedOshi() throws {
        let app = launch(arguments: ["-plusUnlocked"])
        let oshi = app.buttons["appearance.oshi.0"]
        XCTAssertTrue(oshi.waitForExistence(timeout: 5))
        oshi.tap()
        XCTAssertTrue(oshi.wait(for: \.isSelected, toEqual: true, timeout: 5))
        let oshiName = oshi.label
        openPlacement(fromShelfItem: 0, in: app)
        let target = app.buttons["stickerPlacement.target"]
        XCTAssertTrue((target.value as? String)?.hasPrefix("ホーム · ") == true)
        XCTAssertFalse((target.value as? String)?.hasSuffix("すべて") == true, "\(target.value ?? "")")
        waitForCount(1, in: app)
        app.buttons["stickerPlacement.done"].tap()
        waitForPlacedSummary("ホーム 1 / 10 · 予定の詳細 0 / 10", in: app)

        // 「すべて」に戻すと、共通の置き方はまだ空
        app.buttons["appearance.oshi.common"].tap()
        waitForPlacedSummary("ホーム 0 / 10 · 予定の詳細 0 / 10", in: app)
        XCTAssertFalse(oshiName.isEmpty)
    }

    /// 見本の中のステッカーを押すと、ステッカーのタブにして、置く画面を開く。
    @MainActor
    func testTapStickerInPreviewOpensPlacement() throws {
        let app = launchSettings(arguments: ["-seedSampleData", "-sampleStickers", "placed", "-plusUnlocked"])
        openAppearance(in: app)
        selectEditorTab("background", in: app)
        waitForPreview(in: app, containing: ["ステッカー 3 枚"])
        let top = safeAreaTop(in: app)
        // 見本の左下のステッカー（共通の置き方の 1 枚目。枠の横 22%・縦 62%）を押す
        preview(in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.62)).tap()
        XCTAssertTrue(app.buttons["stickerPlacement.done"].waitForExistence(timeout: 5))
        assertStickerPlacementControls(below: top, in: app)
        waitForCount(3, in: app)
        app.buttons["stickerPlacement.cancel"].tap()
        XCTAssertTrue(app.buttons["appearance.tab.sticker"].wait(for: \.isSelected, toEqual: true, timeout: 5))
    }

    /// 棚からステッカーを削除すると、置いたものも消える。
    @MainActor
    func testDeleteFromShelfRemovesPlacements() throws {
        let app = launch(arguments: ["-plusUnlocked"])
        openPlacement(fromShelfItem: 0, in: app)
        waitForCount(1, in: app)
        app.buttons["stickerPlacement.done"].tap()
        waitForPlacedSummary("ホーム 1 / 10 · 予定の詳細 0 / 10", in: app)

        let item = shelfItems(in: app).element(boundBy: 0)
        reveal(item, in: app)
        item.press(forDuration: 1.2)
        let delete = app.buttons["棚から削除"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        // 確認の中の「削除」は、OS の描き方によって 2 つ見つかることがあるので、先頭を押す
        let confirm = app.buttons.matching(identifier: "stickerShelf.confirmDelete").firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(shelfItems(in: app).element(boundBy: 2).waitForNonExistence(timeout: 5))
        XCTAssertEqual(shelfItems(in: app).count, 2)
        waitForPlacedSummary("ホーム 0 / 10 · 予定の詳細 0 / 10", in: app)
        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", containing: "standard", in: app)
    }

    /// 同梱のステッカー（`-bundledStickers`。クマ・ウサギ・ペンライト・うちわ）は、何も作らなくても初めから棚にあり、そのまま置ける。
    @MainActor
    func testBundledStickersAreOnShelfFromStart() throws {
        let app = launchSettings(arguments: ["-seedSampleData", "-bundledStickers", "-plusUnlocked"])
        openAppearance(in: app)
        selectEditorTab("sticker", in: app)
        XCTAssertTrue(shelfItems(in: app).element(boundBy: 3).waitForExistence(timeout: 10))
        XCTAssertEqual(shelfItems(in: app).count, 4)

        openPlacement(fromShelfItem: 0, in: app)
        waitForCount(1, in: app)
        app.buttons["stickerPlacement.done"].tap()
        waitForPlacedSummary("ホーム 1 / 10 · 予定の詳細 0 / 10", in: app)
        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", containing: "stickers:1", in: app)
    }
}

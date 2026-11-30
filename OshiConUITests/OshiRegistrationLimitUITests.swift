//
//  OshiRegistrationLimitUITests.swift
//  OshiConUITests
//

import XCTest

/// 無料で登録できる推しの人数（5 人まで）と、6 人目からの登録の課金画面への導線（#371）。
///
/// 見本の推し（`-seedSampleData`）は 6 人（前の版で 6 人以上登録した無料の人と同じ状態）。
/// メモリ上のストアでは StoreKit に問い合わせないので、Plus の状態は起動引数（`-plusLocked`・`-plusUnlocked`）で固定する。
final class OshiRegistrationLimitUITests: XCTestCase {
    private static let limitTitle = "無料で登録できる推しは 5 人までです"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 見本の推しを入れ、導線を終えた状態で起動し、推しのタブを開く。
    @MainActor
    private func launchOshiList(arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-useInMemoryStore", "-seedSampleData", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"] + arguments
        app.launchEnvironment = [
            "OSHICON_DEFAULT_hasCompletedOnboarding": "YES",
            "OSHICON_DEFAULT_showsPastEvents": "NO"
        ]
        app.launch()
        app.selectTab("推し")
        XCTAssertTrue(oshiRows(in: app).firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(oshiRows(in: app).count, 6)
        return app
    }

    @MainActor
    private func oshiRows(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "oshiList.row")
    }

    @MainActor
    private func tapRegister(in app: XCUIApplication) {
        app.navigationBars["推し"].buttons["推しを登録"].tap()
    }

    /// 2 番目の推し（1 位のカードの下の行のいちばん上）を削除し、一覧の人数が減るまで待つ。
    @MainActor
    private func deleteSecondOshi(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let rows = oshiRows(in: app)
        let count = rows.count
        rows.element(boundBy: 1).tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForExistence(timeout: 5), file: file, line: line)
        app.buttons["推しを削除"].tap()
        let confirm = app.alerts.firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), file: file, line: line)
        confirm.buttons["削除"].tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForNonExistence(timeout: 5), file: file, line: line)
        let deadline = Date().addingTimeInterval(5)
        while rows.count != count - 1, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTAssertEqual(rows.count, count - 1, file: file, line: line)
    }

    /// Plus でないとき: 推しが 6 人・5 人なら「推しを登録」で登録のシートを開かずにアラートを出し、「Plus を見る」で課金画面を開く。
    /// 4 人なら登録のシートが開き、5 人目を登録すると、また止まる。前の版で登録した 6 人目の推しも、今までどおり消せる。
    @MainActor
    func testFreeLimitShowsAlertAndOpensPaywall() throws {
        let app = launchOshiList(arguments: ["-plusLocked"])
        let limitAlert = app.alerts[Self.limitTitle]
        let editorBar = app.navigationBars["推しを登録"]

        // 6 人: アラートを出し、「閉じる」では何も開かない
        tapRegister(in: app)
        XCTAssertTrue(limitAlert.waitForExistence(timeout: 5))
        XCTAssertTrue(limitAlert.staticTexts["Plus にすると、6 人目からも登録できます。"].exists)
        XCTAssertTrue(limitAlert.buttons["Plus を見る"].exists)
        limitAlert.buttons["閉じる"].tap()
        XCTAssertTrue(limitAlert.waitForNonExistence(timeout: 5))
        XCTAssertFalse(editorBar.exists)
        XCTAssertFalse(app.navigationBars["推し活カウントダウン Plus"].exists)

        // 5 人: アラートの「Plus を見る」で課金画面を開く
        deleteSecondOshi(in: app)
        tapRegister(in: app)
        XCTAssertTrue(limitAlert.waitForExistence(timeout: 5))
        limitAlert.buttons["Plus を見る"].tap()
        let paywall = app.navigationBars["推し活カウントダウン Plus"]
        XCTAssertTrue(paywall.waitForExistence(timeout: 5))
        XCTAssertFalse(editorBar.exists)
        app.buttons["plusPaywall.close"].tap()
        XCTAssertTrue(paywall.waitForNonExistence(timeout: 5))

        // 4 人: 登録のシートが開き、5 人目を登録できる
        deleteSecondOshi(in: app)
        tapRegister(in: app)
        XCTAssertTrue(editorBar.waitForExistence(timeout: 5))
        XCTAssertFalse(limitAlert.exists)
        let name = app.textFields["推しの名前"]
        name.tap()
        name.typeText("ミナト")
        editorBar.buttons["保存"].tap()
        XCTAssertTrue(editorBar.waitForNonExistence(timeout: 5))
        XCTAssertEqual(oshiRows(in: app).count, 5)

        // 5 人になったので、また止まる
        tapRegister(in: app)
        XCTAssertTrue(limitAlert.waitForExistence(timeout: 5))
        XCTAssertFalse(editorBar.exists)
    }

    /// Plus なら、推しが 6 人いても登録のシートが開き、7 人目を登録できる。
    @MainActor
    func testPlusRegistersOverFreeLimit() throws {
        let app = launchOshiList(arguments: ["-plusUnlocked"])
        let editorBar = app.navigationBars["推しを登録"]

        tapRegister(in: app)
        XCTAssertTrue(editorBar.waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts[Self.limitTitle].exists)
        let name = app.textFields["推しの名前"]
        name.tap()
        name.typeText("ミナト")
        editorBar.buttons["保存"].tap()
        XCTAssertTrue(editorBar.waitForNonExistence(timeout: 5))
        XCTAssertEqual(oshiRows(in: app).count, 7)
    }
}

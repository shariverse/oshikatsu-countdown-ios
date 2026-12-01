//
//  OshiLabelUITests.swift
//  OshiConUITests
//

import XCTest

/// 推しのラベルの画面（推しの一覧のラベルの表示・推しの編集・ラベルを選ぶシート・ラベルの管理・ホームの絞り込み・予定の入力）。
final class OshiLabelUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 見本の推しと予定（`-seedSampleLabels` なら見本のラベルも）を入れ、メモリ上のストアで起動する。推しの一覧は順位の表示から始める。
    @MainActor
    private func launch(seedsLabels: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-useInMemoryStore", "-seedSampleData", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
            + (seedsLabels ? ["-seedSampleLabels"] : [])
        app.launchEnvironment = [
            "OSHICON_DEFAULT_hasCompletedOnboarding": "YES",
            "OSHICON_DEFAULT_showsPastEvents": "NO",
            "OSHICON_DEFAULT_remindersEnabled": "YES"
        ]
        app.launch()
        return app
    }

    /// 推しの一覧を開き、見せ方のセグメントで `title`（順位・ラベル）を選ぶ。
    @MainActor
    private func showOshiList(_ app: XCUIApplication, grouping title: String) {
        app.selectTab("推し")
        let segment = app.segmentedControls["oshiList.grouping"].buttons[title]
        XCTAssertTrue(segment.waitForExistence(timeout: 5))
        segment.tap()
        XCTAssertTrue(segment.isSelected)
    }

    /// ラベルの表示の節の見出しの読み上げ（並びの順）。
    @MainActor
    private func sectionHeaders(_ app: XCUIApplication) -> [String] {
        let headers = app.descendants(matching: .any).matching(identifier: "oshiList.labelSection")
        return (0..<headers.count).map { headers.element(boundBy: $0).label }
    }

    @MainActor
    func testLabelViewGroupsOshisByLabel() throws {
        let app = launch(seedsLabels: true)
        showOshiList(app, grouping: "ラベル")

        // ラベルの並びの順に見出しを出し、ラベルの無い推しは最後の「ラベルなし」
        let headers = app.descendants(matching: .any).matching(identifier: "oshiList.labelSection")
        XCTAssertTrue(headers.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(sectionHeaders(app), ["舞台、ラベル、2 人", "配信、ラベル、2 人", "声優、ラベル、1 人", "ラベルなし、2 人"])
        // 2 つのラベルを付けた推し（ミナト）は、それぞれの節に出る
        let rows = app.buttons.matching(identifier: "oshiList.row")
        XCTAssertEqual(rows.matching(NSPredicate(format: "label BEGINSWITH %@", "ミナト、")).count, 2)
        // 1 位の推しは大きいカードにせず、行の名前の横の王冠の印から読む
        XCTAssertTrue(rows.matching(NSPredicate(format: "label BEGINSWITH %@", "最推し、LUMINA、")).firstMatch.exists)
        XCTAssertFalse(rows.matching(NSPredicate(format: "label BEGINSWITH %@", "最推し！")).firstMatch.exists)
        // 左上は「並べ替え」の代わりに「ラベルを編集」
        XCTAssertTrue(app.buttons["oshiList.editLabels"].exists)
        XCTAssertFalse(app.navigationBars["推し"].buttons["並べ替え"].exists)

        // 順位の表示に戻すと、1 位の推しのカードと「並べ替え」
        app.segmentedControls["oshiList.grouping"].buttons["順位"].tap()
        XCTAssertTrue(rows.matching(NSPredicate(format: "label BEGINSWITH %@", "最推し！")).firstMatch.waitForExistence(timeout: 2))
        XCTAssertTrue(app.navigationBars["推し"].buttons["並べ替え"].exists)
        XCTAssertTrue(headers.firstMatch.waitForNonExistence(timeout: 2))
    }

    @MainActor
    func testAttachNewLabelFromOshiEditor() throws {
        let app = launch(seedsLabels: false)
        showOshiList(app, grouping: "ラベル")
        // どの推しにもラベルが無いときは、ラベルの付け方を案内し、推しをすべて「ラベルなし」に出す
        XCTAssertTrue(app.staticTexts["oshiList.labelGuide"].waitForExistence(timeout: 5))
        XCTAssertEqual(sectionHeaders(app), ["ラベルなし、6 人"])

        // ミナトの編集から、新しいラベルを作って付ける
        let minato = app.buttons.matching(identifier: "oshiList.row")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "ミナト、"))
            .firstMatch
        minato.tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForExistence(timeout: 2))
        let addLabel = app.buttons["oshiEditor.addLabel"]
        if !addLabel.isHittable {
            app.swipeUp()
        }
        addLabel.tap()
        XCTAssertTrue(app.navigationBars["ラベルを付ける"].waitForExistence(timeout: 2))
        // ラベルがまだ無いときは、ラベルの一覧（見出し）を出さない
        XCTAssertFalse(app.staticTexts["ミナトに付けるラベル"].exists)
        let create = app.buttons["labelPicker.create"]
        XCTAssertFalse(create.isEnabled)
        let name = app.textFields["labelPicker.newName"]
        name.tap()
        name.typeText("ユニット")
        XCTAssertTrue(create.isEnabled)
        create.tap()
        let created = app.buttons.matching(identifier: "labelPicker.row").firstMatch
        XCTAssertTrue(created.waitForExistence(timeout: 2))
        XCTAssertEqual(created.label, "ユニット、0 人")
        XCTAssertTrue(created.isSelected)
        // 同じ名前を入れると、作らずにそのラベルを付けるボタンになる
        name.tap()
        name.typeText("ユニット")
        XCTAssertEqual(create.label, "付ける")
        create.tap()
        XCTAssertEqual(app.buttons.matching(identifier: "labelPicker.row").count, 1)
        app.buttons["labelPicker.done"].tap()

        // 推しの編集に札が出て、「保存」で付く
        XCTAssertTrue(app.buttons["ユニットを外す"].waitForExistence(timeout: 2))
        app.navigationBars["推しを編集"].buttons["保存"].tap()
        let headers = app.descendants(matching: .any).matching(identifier: "oshiList.labelSection")
        XCTAssertTrue(headers.firstMatch.waitForExistence(timeout: 2))
        XCTAssertEqual(sectionHeaders(app), ["ユニット、ラベル、1 人", "ラベルなし、5 人"])

        // 札を外しても、「キャンセル」なら付いたまま
        minato.tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForExistence(timeout: 2))
        let remove = app.buttons["ユニットを外す"]
        if !remove.isHittable {
            app.swipeUp()
        }
        remove.tap()
        XCTAssertTrue(remove.waitForNonExistence(timeout: 2))
        app.navigationBars["推しを編集"].buttons["キャンセル"].tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForNonExistence(timeout: 2))
        XCTAssertEqual(sectionHeaders(app), ["ユニット、ラベル、1 人", "ラベルなし、5 人"])
    }

    @MainActor
    func testManageLabelsRenamesAndDeletes() throws {
        let app = launch(seedsLabels: true)
        showOshiList(app, grouping: "ラベル")
        app.buttons["oshiList.editLabels"].tap()
        XCTAssertTrue(app.navigationBars["ラベル"].waitForExistence(timeout: 2))
        let rows = app.buttons.matching(identifier: "labelManage.row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 2))
        XCTAssertEqual(rows.element(boundBy: 0).label, "舞台、ミナト・レン、2 人")

        // 押すと名前を変える
        rows.element(boundBy: 0).tap()
        let rename = app.alerts["ラベルの名前"]
        XCTAssertTrue(rename.waitForExistence(timeout: 2))
        let field = rename.textFields.firstMatch
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "ステージ")
        rename.buttons["保存"].tap()
        XCTAssertTrue(rows.matching(NSPredicate(format: "label BEGINSWITH %@", "ステージ、")).firstMatch.waitForExistence(timeout: 2))

        // ほかのラベルと同じ名前には変えられない
        rows.element(boundBy: 0).tap()
        XCTAssertTrue(rename.waitForExistence(timeout: 2))
        rename.textFields.firstMatch.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "配信")
        rename.buttons["保存"].tap()
        let duplicate = app.alerts["同じ名前のラベルがあります"]
        XCTAssertTrue(duplicate.waitForExistence(timeout: 2))
        duplicate.buttons["閉じる"].tap()

        // スワイプで削除する。確認で外れる推しを伝え、推しと予定は消えない
        let stream = rows.matching(NSPredicate(format: "label BEGINSWITH %@", "配信、")).firstMatch
        stream.swipeLeft()
        app.buttons["削除"].firstMatch.tap()
        let message = app.staticTexts["ひなた・ソラ の 2 人から、このラベルが外れます。推しと予定は削除されません。"]
        XCTAssertTrue(message.waitForExistence(timeout: 2))
        app.buttons["ラベルを削除"].tap()
        XCTAssertTrue(stream.waitForNonExistence(timeout: 2))
        XCTAssertEqual(rows.count, 2)

        // 推しの一覧に戻ると、消したラベルの推しは「ラベルなし」に入る
        app.navigationBars["ラベル"].buttons.firstMatch.tap()
        let headers = app.descendants(matching: .any).matching(identifier: "oshiList.labelSection")
        XCTAssertTrue(headers.firstMatch.waitForExistence(timeout: 2))
        XCTAssertEqual(sectionHeaders(app), ["ステージ、ラベル、2 人", "声優、ラベル、1 人", "ラベルなし、4 人"])
    }

    @MainActor
    func testManageLabelsReordersByDragging() throws {
        let app = launch(seedsLabels: true)
        showOshiList(app, grouping: "ラベル")
        app.buttons["oshiList.editLabels"].tap()
        let rows = app.buttons.matching(identifier: "labelManage.row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 2))

        // 編集の状態にしないまま、2 番目（配信）の行を長押ししていちばん上までドラッグする
        let cells = app.cells.containing(.button, identifier: "labelManage.row")
        let from = cells.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let top = cells.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        from.press(forDuration: 0.8, thenDragTo: top, withVelocity: .slow, thenHoldForDuration: 1)
        let first = rows.element(boundBy: 0)
        let deadline = Date().addingTimeInterval(10)
        while !first.label.hasPrefix("配信、"), Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTAssertTrue(first.label.hasPrefix("配信、"))

        // 推しの一覧の見出しも、並べ替えた順になる
        app.navigationBars["ラベル"].buttons.firstMatch.tap()
        let headers = app.descendants(matching: .any).matching(identifier: "oshiList.labelSection")
        XCTAssertTrue(headers.firstMatch.waitForExistence(timeout: 2))
        XCTAssertEqual(sectionHeaders(app), ["配信、ラベル、2 人", "舞台、ラベル、2 人", "声優、ラベル、1 人", "ラベルなし、2 人"])
    }

    @MainActor
    func testHomeFiltersByLabelAndPreselectsItsOshi() throws {
        let app = launch(seedsLabels: true)
        // ラベルは「ラベル 舞台」と読み、推しと聞き分けられる
        let stage = app.buttons["ラベル 舞台"]
        XCTAssertTrue(stage.waitForExistence(timeout: 5))
        stage.tap()
        XCTAssertTrue(stage.isSelected)

        // そのラベルの推しの予定をまとめて出し、下に推しの名前を添える。推しなしの予定は出さない
        let caption = app.descendants(matching: .any).matching(identifier: "home.filterCaption").firstMatch
        XCTAssertTrue(caption.waitForExistence(timeout: 2))
        XCTAssertTrue(caption.label.contains("ミナト・レン の予定"))
        XCTAssertTrue(app.buttons["home.featuredEvent"].label.contains("ミナトの誕生日"))
        let rows = app.buttons.matching(identifier: "home.eventRow")
        XCTAssertEqual(rows.count, 2)
        XCTAssertFalse(rows.matching(NSPredicate(format: "label CONTAINS %@", "推しなし")).firstMatch.exists)

        // 予定の追加では、そのラベルのいちばん上の推しを選んでおく
        app.buttons["home.addEvent"].tap()
        XCTAssertTrue(app.navigationBars["予定を追加"].waitForExistence(timeout: 2))
        let oshi = app.buttons["eventEditor.oshi"]
        XCTAssertTrue(oshi.waitForExistence(timeout: 2))
        XCTAssertEqual(oshi.value as? String, "ミナト")
        // 推しの選択肢はラベルの見出しで区切り、2 つのラベルの推し（ミナト）は両方に出て、どちらにもチェックが付く
        oshi.tap()
        let minato = app.buttons.matching(NSPredicate(format: "label == %@", "ミナト"))
        XCTAssertTrue(minato.firstMatch.waitForExistence(timeout: 2))
        XCTAssertEqual(minato.count, 2)
        XCTAssertTrue(minato.element(boundBy: 0).isSelected)
        XCTAssertTrue(minato.element(boundBy: 1).isSelected)
        // 別の推しを選ぶと、選んだ推しになる
        app.buttons.matching(NSPredicate(format: "label == %@", "レン")).firstMatch.tap()
        XCTAssertTrue(oshi.waitForExistence(timeout: 2))
        XCTAssertEqual(oshi.value as? String, "レン")
        app.navigationBars["予定を追加"].buttons["キャンセル"].tap()

        // 「すべて」に戻すと、添え書きを消す
        app.buttons["すべて"].tap()
        XCTAssertTrue(caption.waitForNonExistence(timeout: 2))
    }
}

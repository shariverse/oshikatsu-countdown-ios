//
//  PhotoCropUITests.swift
//  OshiConUITests
//

import XCTest

/// 推しの写真を選ぶ → 調整画面 → 保存の導線。
///
/// `PhotosPicker` は別プロセスの画面で操作できないので、`-useTestPhoto` で「写真を選ぶ」をテスト用に生成した画像を選ぶボタンに替える
/// （`LaunchOptions.usesTestPhoto`。メモリ上のストアのときだけ効く）。
final class PhotoCropUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(hasCompletedOnboarding: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-useInMemoryStore", "-useTestPhoto", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launchEnvironment = [
            "OSHICON_DEFAULT_hasCompletedOnboarding": hasCompletedOnboarding ? "YES" : "NO",
            "OSHICON_DEFAULT_showsPastEvents": "NO"
        ]
        app.launch()
        return app
    }

    /// 調整画面の「完了」「やめる」（名前の欄のキーボードの確定キーと取り違えないよう識別子で探す）。
    @MainActor
    private func cropDone(in app: XCUIApplication) -> XCUIElement {
        app.buttons["photoCrop.done"]
    }

    @MainActor
    private func cropCancel(in app: XCUIApplication) -> XCUIElement {
        app.buttons["photoCrop.cancel"]
    }

    /// 調整画面の見出し。
    @MainActor
    private func cropTitle(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts["移動と拡大・縮小"]
    }

    /// 写真があるときの入口（写真とその下の「写真を編集」）。押すとメニューを開く。
    @MainActor
    private func photoMenu(in app: XCUIApplication) -> XCUIElement {
        app.buttons["写真を編集"]
    }

    /// 「写真を編集」のメニューを開き、項目 `item` を押す。
    @MainActor
    private func choosePhotoMenuItem(_ item: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let menu = photoMenu(in: app)
        XCTAssertTrue(menu.waitForExistence(timeout: 5), file: file, line: line)
        menu.tap()
        let button = app.buttons[item]
        XCTAssertTrue(button.waitForExistence(timeout: 5), file: file, line: line)
        button.tap()
    }

    @MainActor
    func testOnboardingPickPhotoShowsCropScreenAndCancelKeepsNoPhoto() throws {
        let app = launch(hasCompletedOnboarding: false)
        XCTAssertTrue(app.navigationBars["ステップ 1 / 2"].waitForExistence(timeout: 5))

        app.buttons["写真を選ぶ"].tap()
        XCTAssertTrue(cropTitle(in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(cropDone(in: app).exists)

        // 「やめる」で、写真を選ぶ前（写真なし）に戻る
        cropCancel(in: app).tap()
        XCTAssertTrue(app.navigationBars["ステップ 1 / 2"].waitForExistence(timeout: 5))
        XCTAssertFalse(cropTitle(in: app).exists)
        XCTAssertTrue(app.buttons["写真を選ぶ"].exists)
        XCTAssertFalse(photoMenu(in: app).exists)
    }

    /// 推しの一覧から「ミナト」を写真つきで登録し、一覧の行を返す（写真は調整画面で何も変えずに「完了」）。
    @MainActor
    private func registerOshiWithPhoto(in app: XCUIApplication) -> XCUIElement {
        app.selectTab("推し")
        app.navigationBars["推し"].buttons["推しを登録"].tap()
        XCTAssertTrue(app.navigationBars["推しを登録"].waitForExistence(timeout: 5))
        let name = app.textFields["推しの名前"]
        name.tap()
        // 入れたらキーボードを閉じる（確定キーの「完了」と調整画面の「完了」を取り違えないため）
        name.typeText("ミナト\n")
        app.buttons["写真を選ぶ"].tap()
        XCTAssertTrue(cropTitle(in: app).waitForExistence(timeout: 5))
        cropDone(in: app).tap()
        XCTAssertTrue(photoMenu(in: app).waitForExistence(timeout: 5))
        app.navigationBars["推しを登録"].buttons["保存"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "ミナト")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.images["oshiAvatar.photo"].waitForExistence(timeout: 5))
        return row
    }

    @MainActor
    func testCropAndSaveShowsPhotoThenCancelKeepsIt() throws {
        let app = launch(hasCompletedOnboarding: true)
        app.selectTab("推し")
        app.navigationBars["推し"].buttons["推しを登録"].tap()
        XCTAssertTrue(app.navigationBars["推しを登録"].waitForExistence(timeout: 5))
        let name = app.textFields["推しの名前"]
        name.tap()
        // 入れたらキーボードを閉じる（確定キーの「完了」と調整画面の「完了」を取り違えないため）
        name.typeText("ミナト\n")

        // 写真を選ぶと調整画面が出る。ピンチで拡大してから「完了」
        app.buttons["写真を選ぶ"].tap()
        XCTAssertTrue(cropTitle(in: app).waitForExistence(timeout: 5))
        let photo = app.descendants(matching: .any)["調整中の写真"]
        XCTAssertTrue(photo.exists)
        let before = photo.value as? String
        photo.pinch(withScale: 2, velocity: 1)
        // 指を離したあとの補正のアニメーションを待つ
        let deadline = Date().addingTimeInterval(5)
        while photo.value as? String == before, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTAssertNotEqual(photo.value as? String, before)
        cropDone(in: app).tap()

        // 調整した写真がプレビューに入り、入口が「写真を編集」（メニュー）になる
        XCTAssertTrue(photoMenu(in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["写真を選ぶ"].exists)
        app.navigationBars["推しを登録"].buttons["保存"].tap()

        // 推しの一覧の行のアバターに写真が出る。開き直すと、保存した写真がある
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "ミナト")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.images["oshiAvatar.photo"].waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForExistence(timeout: 5))
        XCTAssertTrue(photoMenu(in: app).waitForExistence(timeout: 5))

        // メニューの「写真を変える」で選び直して「やめる」と、前の写真のまま
        choosePhotoMenuItem("写真を変える", in: app)
        XCTAssertTrue(cropTitle(in: app).waitForExistence(timeout: 5))
        cropCancel(in: app).tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForExistence(timeout: 5))
        XCTAssertTrue(photoMenu(in: app).waitForExistence(timeout: 5))

        // 保存してある写真から「位置を調整」で開き直し、何も変えずに「完了」しても写真はそのまま
        choosePhotoMenuItem("位置を調整", in: app)
        XCTAssertTrue(cropTitle(in: app).waitForExistence(timeout: 5))
        cropDone(in: app).tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForExistence(timeout: 5))
        XCTAssertTrue(photoMenu(in: app).waitForExistence(timeout: 5))
    }

    /// 「写真を外す」のあと、保存するまでは「写真を元に戻す」で戻せる。外したまま保存すると写真なしになる。
    @MainActor
    func testRemovePhotoCanBeRestoredUntilSaved() throws {
        let app = launch(hasCompletedOnboarding: true)
        let row = registerOshiWithPhoto(in: app)
        row.tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForExistence(timeout: 5))

        // 外すと「写真を選ぶ」と「写真を元に戻す」になり、元に戻すと写真のメニューに戻る
        choosePhotoMenuItem("写真を外す", in: app)
        let restore = app.buttons["写真を元に戻す"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["写真を選ぶ"].exists)
        XCTAssertFalse(photoMenu(in: app).exists)
        restore.tap()
        XCTAssertTrue(photoMenu(in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(restore.exists)

        // 写真を外したあとに選んで「やめる」と、写真なしのまま
        choosePhotoMenuItem("写真を外す", in: app)
        XCTAssertTrue(app.buttons["写真を選ぶ"].waitForExistence(timeout: 5))
        app.buttons["写真を選ぶ"].tap()
        XCTAssertTrue(cropTitle(in: app).waitForExistence(timeout: 5))
        cropCancel(in: app).tap()
        XCTAssertTrue(app.buttons["写真を選ぶ"].waitForExistence(timeout: 5))
        XCTAssertFalse(photoMenu(in: app).exists)

        // 外したまま保存すると、開き直しても写真なし
        app.navigationBars["推しを編集"].buttons["保存"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.images["oshiAvatar.photo"].waitForNonExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.navigationBars["推しを編集"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["写真を選ぶ"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["写真を元に戻す"].exists)
    }

    /// 選んだばかり（保存する前）の写真を外して元に戻すと、その写真のまま保存できる。
    @MainActor
    func testRestoreJustSelectedPhoto() throws {
        let app = launch(hasCompletedOnboarding: true)
        app.selectTab("推し")
        app.navigationBars["推し"].buttons["推しを登録"].tap()
        XCTAssertTrue(app.navigationBars["推しを登録"].waitForExistence(timeout: 5))
        let name = app.textFields["推しの名前"]
        name.tap()
        name.typeText("ミナト\n")
        app.buttons["写真を選ぶ"].tap()
        XCTAssertTrue(cropTitle(in: app).waitForExistence(timeout: 5))
        cropDone(in: app).tap()

        choosePhotoMenuItem("写真を外す", in: app)
        let restore = app.buttons["写真を元に戻す"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5))
        restore.tap()
        XCTAssertTrue(photoMenu(in: app).waitForExistence(timeout: 5))
        app.navigationBars["推しを登録"].buttons["保存"].tap()

        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "ミナト")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.images["oshiAvatar.photo"].waitForExistence(timeout: 5))
    }
}

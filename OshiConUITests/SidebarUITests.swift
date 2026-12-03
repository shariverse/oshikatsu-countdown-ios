//
//  SidebarUITests.swift
//  OshiConUITests
//

import XCTest

/// iPad の広い画面のサイドバー（`NavigationSplitView`）の UI テスト。
///
/// サイドバーは iPad の広い画面だけなので、iPhone（CI の Simulator）ではどれも飛ばす。iPad の Simulator で流して確かめる。
final class SidebarUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 導線を終えた状態で、メモリ上のストアで起動する（`OshiConUITests` と同じ初期値）。
    @MainActor
    private func launch(arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // 文言で要素を探すので、Simulator の言語にかかわらず日本語で起動する
        app.launchArguments = ["-useInMemoryStore", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"] + arguments
        app.launchEnvironment = [
            "OSHICON_DEFAULT_hasCompletedOnboarding": "YES",
            "OSHICON_DEFAULT_showsPastEvents": "NO",
            "OSHICON_DEFAULT_remindersEnabled": "YES"
        ]
        app.launch()
        return app
    }

    /// iPad のサイドバーで、予定の詳細を開いたまま推し・設定に切り替えても落ちない（#331）。ホームに戻ると最初の画面になる。
    @MainActor
    func testSidebarSwitchWhileEventDetailIsOpen() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "サイドバーは iPad の広い画面だけ")
        let app = launch(arguments: ["-seedSampleData"])
        let featured = app.buttons["home.featuredEvent"].firstMatch
        XCTAssertTrue(featured.waitForExistence(timeout: 5))
        featured.tap()
        XCTAssertTrue(app.buttons["eventDetail.pin"].waitForExistence(timeout: 5))

        selectSidebarItem(at: 1, in: app)
        XCTAssertTrue(app.buttons["oshiList.row"].firstMatch.waitForExistence(timeout: 5))
        selectSidebarItem(at: 2, in: app)
        XCTAssertTrue(app.switches["settings.reminders"].waitForExistence(timeout: 5))

        selectSidebarItem(at: 0, in: app)
        XCTAssertTrue(featured.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["eventDetail.pin"].exists)
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// iPad のサイドバーで設定を選ぶと、設定の行（着せ替え・オープンソースライセンス）を押して開ける（#339）。
    /// iOS 17・18 の縦向きでは、選んだ後もサイドバーが右の列に重なったまま残り、行を押してもサイドバーが閉じるだけで開かなかった。
    /// CI（iOS 26 の iPhone）では飛ばすので、iOS 17.5・18.6 の iPad の Simulator で流して確かめる
    @MainActor
    func testSidebarSettingsRowsOpenDestinations() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "サイドバーは iPad の広い画面だけ")
        // サイドバーが右の列に重なるのは縦向き（横向きでは並べて出す）
        XCUIDevice.shared.orientation = .portrait
        let app = launch()
        selectSidebarItem(at: 2, in: app)

        let appearance = app.buttons["settings.appearance"]
        XCTAssertTrue(appearance.waitForExistence(timeout: 5))
        appearance.tap()
        let appearanceBar = app.navigationBars["着せ替え"]
        XCTAssertTrue(appearanceBar.waitForExistence(timeout: 5))
        appearanceBar.buttons["設定"].tap()
        XCTAssertTrue(appearance.waitForExistence(timeout: 5))

        // いちばん下の行なので、画面の外なら下まで送る（Form は画面の外の行を作らない）
        let licenses = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "オープンソースライセンス")).firstMatch
        for _ in 0..<5 where !(licenses.exists && licenses.isHittable) {
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(licenses.waitForExistence(timeout: 5))
        licenses.tap()
        XCTAssertTrue(app.navigationBars["オープンソースライセンス"].waitForExistence(timeout: 5))
    }

    /// サイドバーの `index` 番目（ホーム・推し・設定の順）を押す。行の ID（`sidebar.<タブ>`）で探す。
    /// 並びの位置では探さない（右の列の一覧もセルを持つので、取り違える）。縦向きでサイドバーが隠れていたら出してから押す
    @MainActor
    private func selectSidebarItem(at index: Int, in app: XCUIApplication) {
        // 行の ID は、行の文字にもアイコンの画像にも付く（画像は押せない）ので、文字を探す
        let item = app.staticTexts["sidebar.\(["home", "oshi", "settings"][index])"].firstMatch
        if !(item.exists && item.isHittable) {
            let toggle = app.buttons["ToggleSidebar"].firstMatch
            if toggle.exists {
                toggle.tap()
            }
        }
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.tap()
    }
}

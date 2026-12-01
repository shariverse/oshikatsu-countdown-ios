//
//  AppearanceCardUITests.swift
//  OshiConUITests
//

import XCTest

/// 着せ替えの画面の「カード」のタブ（先頭の予定のカードの見た目・透け具合・一覧のカードも透かす）と、ホームに効くかの導線。
/// 起動と操作は `AppearanceUITestCase`。カードの見た目はホームだけに効き、予定の詳細には効かない。
final class AppearanceCardUITests: AppearanceUITestCase {
    /// 「カード」のタブの見た目のボタン（`oshiColor`・`glass`・`oshiPhoto`）を押して選ぶ。押した後に選ばれたことを確かめ、選ばれていなければ押し直す。
    @MainActor
    private func selectLook(_ look: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons["appearance.cardLook.\(look)"]
        reveal(button, in: app)
        XCTAssertTrue(button.exists, look, file: file, line: line)
        button.waitUntilStill()
        for _ in 0..<3 where !button.isSelected {
            button.tap()
            _ = button.wait(for: \.isSelected, toEqual: true, timeout: 5)
        }
        XCTAssertTrue(button.isSelected, look, file: file, line: line)
    }

    /// Plus の人: 予定の詳細の見本では「カード」のタブが効かないことを案内し、「ホームで見る」でホームの見本にする。
    /// 見た目・透け具合・一覧のカードが見本とホームに効く。予定の詳細は変わらない。
    @MainActor
    func testCardLookAppliesToHome() throws {
        let app = launchSettings(arguments: ["-plusUnlocked", "-seedSampleData"])
        openAppearance(in: app)

        // 予定の詳細の見本には効かないので、見本の上に案内と「ホームで見る」を出し、押すとホームの見本にする
        let detail = app.buttons["appearance.previewKind.eventDetail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
        detail.tap()
        waitForPreviewLabel("予定の詳細の見本", in: app)
        selectEditorTab("card", in: app)
        let notice = app.descendants(matching: .any)["appearance.preview.notice"].firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        XCTAssertTrue(notice.label.contains("カードの見た目は予定の詳細に映りません"), notice.label)
        app.buttons["appearance.preview.showHome"].tap()
        waitForPreviewLabel("ホームの見本", in: app)
        XCTAssertTrue(app.buttons["appearance.previewKind.home"].isSelected)
        XCTAssertTrue(notice.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["appearance.cardLook.oshiColor"].isSelected)

        // 推し色のときは、透かすものが無いので透け具合は値を見せたまま押せない
        let transparency = app.sliders["appearance.cardTransparency"]
        reveal(transparency, in: app, needsHittable: false)
        XCTAssertTrue(transparency.exists)
        XCTAssertFalse(transparency.isEnabled)
        XCTAssertEqual(transparency.value as? String, "40%")

        // ガラスにすると見本に映り、透け具合を動かせる
        selectLook("glass", in: app)
        waitForPreview(in: app, containing: ["カードの見た目 ガラス", "透け具合 40%"])
        XCTAssertTrue(transparency.isEnabled)
        assertPreviewVisible(besides: transparency, in: app)
        let moved = move(transparency, to: 1, in: app)
        waitForPreview(in: app, containing: ["カードの見た目 ガラス", "透け具合 \(moved)"])

        // 一覧のカードも透かす
        toggle("appearance.cardListToggle", in: app, to: "1")
        waitForPreview(in: app, containing: ["カードの見た目 ガラス", "一覧のカードも透かす"])

        // ホームに効き、予定の詳細には効かない
        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", in: app, equalTo: "cardGlass,listGlass")
        let featured = app.buttons["home.featuredEvent"]
        XCTAssertTrue(featured.waitForExistence(timeout: 5))
        featured.tap()
        waitForMarker("eventDetail.appearance", in: app, equalTo: "standard")

        // 推しの写真にして一覧のカードを戻すと、透け具合は押せなくなり、ホームのカードは推しの写真になる
        app.navigationBars.firstMatch.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["home.addEvent"].waitForExistence(timeout: 5))
        app.selectTab("設定")
        openAppearance(in: app)
        selectEditorTab("card", in: app)
        selectLook("oshiPhoto", in: app)
        toggle("appearance.cardListToggle", in: app, to: "0")
        waitForPreview(in: app, containing: ["カードの見た目 推しの写真"])
        reveal(transparency, in: app, needsHittable: false)
        XCTAssertFalse(transparency.isEnabled)
        XCTAssertEqual(transparency.value as? String, moved)
        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", in: app, equalTo: "cardPhoto")
    }

    /// Plus でない人: カードの見た目を選ぶと見本に映るが、ホームは推し色のまま。
    @MainActor
    func testCardLookWithoutPlusOnlyInPreview() throws {
        let app = launchSettings(arguments: ["-plusLocked", "-seedSampleData"])
        openAppearance(in: app)
        selectEditorTab("card", in: app)
        waitForPreviewLabel("ホームの見本", in: app)
        selectLook("glass", in: app)
        toggle("appearance.cardListToggle", in: app, to: "1")
        waitForPreview(in: app, containing: ["カードの見た目 ガラス", "透け具合 40%", "一覧のカードも透かす"])

        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", in: app, equalTo: "standard")
    }
}

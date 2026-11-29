//
//  AppearanceDecorationShapeUITests.swift
//  OshiConUITests
//

import XCTest

/// 着せ替えの飾りの形と並べ方（1.4.0 の案 B2）。「飾り」のタブで選び、見本・全画面の試着・ホーム・予定の詳細に効くこと。
///
/// 形は `appearance.decorationShape.<形の生の値>`、並べ方は `appearance.decorationArrangement.<並べ方の生の値>` のボタン（選んでいるものは選択中）。
/// 見本は読み上げの値（`飾りの形 ハート`・`飾りの並べ方 ちらす`）で、ホームと予定の詳細は地の口（`decoration:<形>:<並べ方>`）で確かめる。
final class AppearanceDecorationShapeUITests: AppearanceUITestCase {
    /// 飾りが OFF のときは形と並べ方を押せない → ON にして選ぶと見本と全画面の試着に映り、ホームと予定の詳細にも効く。
    @MainActor
    func testDecorationShapeAndArrangement() throws {
        let app = launchSettings(arguments: ["-plusUnlocked", "-seedSampleData"])
        openAppearance(in: app)
        selectEditorTab("decoration", in: app)

        // 既定は丸・ならべる。飾りが OFF のときは押せない
        let circle = app.buttons["appearance.decorationShape.circle"]
        let heart = app.buttons["appearance.decorationShape.heart"]
        let grid = app.buttons["appearance.decorationArrangement.grid"]
        let scatter = app.buttons["appearance.decorationArrangement.scatter"]
        reveal(heart, in: app, needsHittable: false)
        XCTAssertTrue(heart.exists)
        XCTAssertFalse(heart.isEnabled)
        XCTAssertTrue(circle.isSelected)
        reveal(scatter, in: app, needsHittable: false)
        XCTAssertFalse(scatter.isEnabled)
        XCTAssertTrue(grid.isSelected)

        toggle("appearance.decorationToggle", in: app, to: "1")
        waitForPreview(in: app, containing: ["推しの写真の飾りあり", "飾りの形 丸", "飾りの並べ方 ならべる"])

        // 形を選ぶと、選んだ形だけが選択中になり、見本に映る
        choose(heart, in: app)
        XCTAssertFalse(circle.isSelected)
        waitForPreview(in: app, containing: ["飾りの形 ハート", "飾りの並べ方 ならべる", "飾りの濃さ 40%", "飾りの量 25%"])

        // 並べ方を「ちらす」にしても、形はそのまま
        choose(scatter, in: app)
        XCTAssertFalse(grid.isSelected)
        waitForPreview(in: app, containing: ["飾りの形 ハート", "飾りの並べ方 ちらす"])

        // ほかの形もそれぞれ選べる。設定を変えている間も、見本は画面の中にある
        for (shape, title) in [("star", "星"), ("canBadge", "缶バッジ"), ("cheki", "チェキ")] {
            let button = app.buttons["appearance.decorationShape.\(shape)"]
            choose(button, in: app)
            assertPreviewVisible(besides: button, in: app)
            waitForPreview(in: app, containing: ["飾りの形 \(title)", "飾りの並べ方 ちらす"])
        }

        // 全画面の試着にも映る
        app.buttons["appearance.fullScreen"].tap()
        waitForPreviewLabel("ホームの見本", of: "appearance.tryOn.preview", in: app)
        let tryOn = app.descendants(matching: .any)["appearance.tryOn.preview"].firstMatch
        let tryOnValue = tryOn.value as? String ?? ""
        XCTAssertTrue(tryOnValue.contains("飾りの形 チェキ") && tryOnValue.contains("飾りの並べ方 ちらす"), tryOnValue)
        app.buttons["appearance.tryOn.close"].tap()
        XCTAssertTrue(app.navigationBars["着せ替え"].waitForExistence(timeout: 5))

        // ホームと予定の詳細に、選んだ形と並べ方の飾りが効く
        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", in: app, equalTo: "decoration:cheki:scatter")
        addEventAndOpenDetail(in: app)
        waitForMarker("eventDetail.appearance", in: app, equalTo: "decoration:cheki:scatter")
    }

    /// Plus でない人も形と並べ方を選んで見本で試せるが、ホームは標準のまま。
    @MainActor
    func testDecorationShapeWithoutPlusOnlyInPreview() throws {
        let app = launchSettings(arguments: ["-plusLocked", "-seedSampleData"])
        openAppearance(in: app)
        selectEditorTab("decoration", in: app)
        toggle("appearance.decorationToggle", in: app, to: "1")
        choose(app.buttons["appearance.decorationShape.star"], in: app)
        choose(app.buttons["appearance.decorationArrangement.scatter"], in: app)
        waitForPreview(in: app, containing: ["飾りの形 星", "飾りの並べ方 ちらす"])

        leaveAppearance(toTab: "ホーム", in: app)
        waitForMarker("home.appearance", in: app, equalTo: "standard")
    }

    /// 形・並べ方のボタンを押して選ぶ。押した後に選ばれたことを確かめ、選ばれていなければ押し直す（遅い Simulator では短いタッチが効かないことがある）。
    @MainActor
    private func choose(_ button: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        reveal(button, in: app)
        XCTAssertTrue(button.exists, button.identifier, file: file, line: line)
        button.waitUntilStill()
        for _ in 0..<3 where !button.isSelected {
            button.tap()
            _ = button.wait(for: \.isSelected, toEqual: true, timeout: 5)
        }
        XCTAssertTrue(button.isSelected, button.identifier, file: file, line: line)
    }
}

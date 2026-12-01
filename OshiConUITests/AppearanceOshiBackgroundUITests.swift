//
//  AppearanceOshiBackgroundUITests.swift
//  OshiConUITests
//

import XCTest

/// 推しごとの背景の写真（「背景」のタブの「共通」と推しの枠）が、着せ替えの画面の見本と、ホームの絞り込み・予定の詳細に効くかの導線。
/// 起動と操作は `AppearanceUITestCase`。見本の推し（`-seedSampleData`）は、並びの 1 番目が LUMINA、2 番目がミナト。
/// ピン留めのライブは LUMINA、ミナトの予定は誕生日だけ。
final class AppearanceOshiBackgroundUITests: AppearanceUITestCase {
    /// 見本の読み上げの値に `text` が無くなるまで待つ。遅い Simulator では待ちが時間切れで返ることがあるので、待った後の値で確かめる。
    @MainActor
    private func waitForPreview(in app: XCUIApplication, notContaining text: String, file: StaticString = #filePath, line: UInt = #line) {
        let element = preview(in: app)
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "NOT (value CONTAINS %@)", text), object: element)
        _ = XCTWaiter().wait(for: [expectation], timeout: 5)
        let value = element.value as? String ?? "nil"
        XCTAssertFalse(value.contains(text), "見本の値: \(value)", file: file, line: line)
    }

    /// 「背景」のタブの、選んでいる推しの写真の行（読み上げの値は、写真があるか）。
    @MainActor
    private func backgroundPhoto(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["appearance.backgroundPhoto"].firstMatch
    }

    /// タブの下の札（読み上げの値は、効く画面とどの推しの分か）の値。
    @MainActor
    private func effectsValue(in app: XCUIApplication) -> String {
        app.descendants(matching: .any)["appearance.effects"].firstMatch.value as? String ?? "nil"
    }

    /// ホームの絞り込み（`title` の推し、または「すべて」）を押す。
    @MainActor
    private func filterHome(by title: String, in app: XCUIApplication) {
        let chip = app.buttons[title].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5), title)
        chip.tap()
    }

    /// 予定の詳細から前の画面（ホーム）に戻る。
    @MainActor
    private func leaveDetail(in app: XCUIApplication) {
        app.navigationBars.firstMatch.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["home.addEvent"].waitForExistence(timeout: 5))
    }

    /// 共通の写真と推しの写真を選ぶと、見本は推しの帯で選んでいる推しで映し、ホームは絞り込んでいる推し、予定の詳細はその予定の推しの写真を敷く。
    /// 推しの帯の点（読み上げの値）は、その推しだけの着せ替えがあるかを示す。
    @MainActor
    func testOshiBackgroundFollowsFilterAndEventDetail() throws {
        let app = launchSettings(arguments: ["-plusUnlocked", "-seedSampleData"])
        openAppearance(in: app)
        selectEditorTab("background", in: app)

        // 初めは推しの帯の「すべて」を選んでいる。共通の写真を選ぶと、すべてのホームの見本に映り、「すべて」に点が付く
        let common = selectEditingOshi("common", in: app)
        XCTAssertEqual(common.label, "すべて")
        XCTAssertEqual(common.value as? String ?? "", "")
        XCTAssertTrue(backgroundPhoto(in: app).label.contains("共通の背景"), backgroundPhoto(in: app).label)
        XCTAssertEqual(backgroundPhoto(in: app).value as? String, "背景の写真なし")
        XCTAssertTrue(effectsValue(in: app).contains("共通の分"), effectsValue(in: app))
        pickAndCropPhoto(in: app)
        waitForPreview(in: app, containing: ["背景の写真あり"])
        waitForPreview(in: app, notContaining: "推しの背景の写真あり")
        XCTAssertEqual(common.value as? String, "共通の着せ替えあり")
        XCTAssertEqual(backgroundPhoto(in: app).value as? String, "背景の写真あり")

        // ミナトを選ぶと、見本のホームはミナトで絞り込む。ミナトの写真はまだ無いので共通の写真のまま
        let minato = selectEditingOshi("1", in: app)
        XCTAssertEqual(minato.label, "ミナト")
        XCTAssertEqual(minato.value as? String ?? "", "")
        XCTAssertFalse(common.isSelected)
        XCTAssertTrue(backgroundPhoto(in: app).label.contains("ミナトの背景"), backgroundPhoto(in: app).label)
        XCTAssertEqual(backgroundPhoto(in: app).value as? String, "背景の写真なし")
        XCTAssertTrue(effectsValue(in: app).contains("ミナトの分"), effectsValue(in: app))
        XCTAssertTrue(app.buttons["appearance.selectPhoto"].label.contains("写真を選ぶ"))
        waitForPreview(in: app, containing: ["背景の写真あり"])
        waitForPreview(in: app, notContaining: "推しの背景の写真あり")

        // ミナトの写真を選ぶと、ホームと予定の詳細の見本はミナトの写真になり、帯のミナトに点が付く
        pickAndCropPhoto(in: app)
        waitForPreview(in: app, containing: ["推しの背景の写真あり"])
        XCTAssertEqual(minato.value as? String, "推しの着せ替えあり")
        XCTAssertEqual(backgroundPhoto(in: app).value as? String, "背景の写真あり")
        app.buttons["appearance.previewKind.eventDetail"].tap()
        waitForPreviewLabel("予定の詳細の見本", in: app)
        waitForPreview(in: app, containing: ["推しの背景の写真あり"])
        app.buttons["appearance.previewKind.home"].tap()
        waitForPreviewLabel("ホームの見本", in: app)

        // 飾りのタブは、ミナトを選んでいても全員共通
        selectEditorTab("decoration", in: app)
        XCTAssertTrue(effectsValue(in: app).contains("全員共通"), effectsValue(in: app))
        XCTAssertTrue(app.staticTexts["ミナトを選んでいても、飾りはすべての推しの画面に効きます"].exists)
        selectEditorTab("background", in: app)

        // 「すべて」に戻すと、見本は絞り込まないホームで、共通の写真
        selectEditingOshi("common", in: app)
        XCTAssertTrue(app.buttons["appearance.selectPhoto"].label.contains("写真を変える"))
        waitForPreview(in: app, notContaining: "推しの背景の写真あり")
        waitForPreview(in: app, containing: ["背景の写真あり"])

        leaveAppearance(toTab: "ホーム", in: app)
        assertHomeAndDetailFollowOshi(in: app)
    }

    /// 共通の写真とミナトの写真を選んだ後の、ホームと予定の詳細の地。
    @MainActor
    private func assertHomeAndDetailFollowOshi(in app: XCUIApplication) {
        // ホーム: すべては共通の写真、ミナトで絞り込むとミナトの写真、写真の無い LUMINA は共通の写真
        waitForMarker("home.appearance", in: app, equalTo: "photo")
        filterHome(by: "ミナト", in: app)
        waitForMarker("home.appearance", in: app, equalTo: "oshiPhoto")
        filterHome(by: "LUMINA", in: app)
        waitForMarker("home.appearance", in: app, equalTo: "photo")

        // 予定の詳細: ミナトの誕生日はミナトの写真、LUMINA のライブは共通の写真
        filterHome(by: "ミナト", in: app)
        waitForMarker("home.appearance", in: app, equalTo: "oshiPhoto")
        let featured = app.buttons["home.featuredEvent"].firstMatch
        XCTAssertTrue(featured.waitForExistence(timeout: 5))
        XCTAssertTrue(featured.label.contains("ミナト"), featured.label)
        featured.tap()
        waitForMarker("eventDetail.appearance", in: app, equalTo: "oshiPhoto")
        leaveDetail(in: app)

        filterHome(by: "すべて", in: app)
        waitForMarker("home.appearance", in: app, equalTo: "photo")
        XCTAssertTrue(featured.waitForExistence(timeout: 5))
        XCTAssertTrue(featured.label.contains("LUMINA"), featured.label)
        featured.tap()
        waitForMarker("eventDetail.appearance", in: app, equalTo: "photo")
    }
}

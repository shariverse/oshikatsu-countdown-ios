//
//  AppStoreScreenshotTests+Appearance.swift
//  OshiConUITests
//

import XCTest

/// App Store 用スクリーンショットのうち、Plus の着せ替え（7・8 枚目と、クリエイティブアセットの着せ替えたホーム）と、
/// 画面の上に大きく重ねる部分の位置。撮影の起動と添付は `AppStoreScreenshotTests`。
extension AppStoreScreenshotTests {
    /// Plus の着せ替え: 着せ替えたホーム（背景の写真と飾り）、着せ替えの画面、全画面の試着、「アイコン」のタブ。
    @MainActor
    func capturePlusAppearance() {
        let app = launch(["-sampleAppearance"], plus: true)
        XCTAssertTrue(featuredCard(in: app).waitForExistence(timeout: Self.timeout))
        XCTAssertTrue(app.descendants(matching: .any)["home.appearance"].firstMatch.waitForExistence(timeout: Self.timeout))
        // 背景の写真の取り込みと、ぼかしが描かれるのを待つ
        Thread.sleep(forTimeInterval: 2)
        capture("appearance-home")

        // 着せ替えの画面（見本と、設定のトレーの「背景」のタブ）
        openSection(.settings, in: app)
        let appearanceRow = app.buttons["settings.appearance"]
        XCTAssertTrue(appearanceRow.waitForExistence(timeout: Self.timeout))
        appearanceRow.tap()
        XCTAssertTrue(app.descendants(matching: .any)["appearance.preview"].firstMatch.waitForExistence(timeout: Self.timeout))
        Thread.sleep(forTimeInterval: 1.5)
        capture("appearance-editor")

        // 全画面の試着（ホームの見本を画面いっぱいに）
        let fullScreen = app.buttons["appearance.fullScreen"]
        XCTAssertTrue(fullScreen.waitForExistence(timeout: Self.timeout))
        fullScreen.tap()
        XCTAssertTrue(app.descendants(matching: .any)["appearance.tryOn.preview"].firstMatch.waitForExistence(timeout: Self.timeout))
        Thread.sleep(forTimeInterval: 1.5)
        capture("appearance-tryon")
        let close = app.buttons["appearance.tryOn.close"]
        XCTAssertTrue(close.waitForExistence(timeout: Self.timeout))
        close.tap()

        // 「アイコン」のタブ。8 枚目の色（screenshots.html の PALETTES.purple）にそろえて、紫のアイコンを選ぶ
        selectEditorTab("icon", in: app)
        let purple = app.buttons["appearance.icon.purple"]
        XCTAssertTrue(purple.waitForExistence(timeout: Self.timeout))
        revealInTray(purple, in: app)
        for _ in 0..<3 where !purple.isSelected {
            purple.tap()
            _ = purple.wait(for: \.isSelected, toEqual: true, timeout: 5)
        }
        XCTAssertTrue(purple.isSelected)
        Thread.sleep(forTimeInterval: 1)
        capture("appearance-icon")
    }

    /// Plus の推しごとの背景: 2 番目の推し（声優。`-sampleOshiBackground voice-actor`）の背景にその推しの写真を入れ、ホームをその推しで絞り込む。
    /// 絞り込みのボタンの名前は推しの名前（言語で変わる）なので、どの言語でも同じ名前の 1 番目の推し（LUMINA）のとなりのボタンを押す
    /// （推しの並びは、LUMINA・声優の推し・… の順。`SampleData.Role`）。
    /// 押すと一覧が入れ替わり、並びの番号で引いたボタンは読み直せなくなるので、先に位置を控えて座標で押し、効いたかは UI テストの口で確かめる。
    @MainActor
    func captureOshiBackground() {
        let app = launch(["-sampleOshiBackground", "voice-actor"], plus: true)
        XCTAssertTrue(featuredCard(in: app).waitForExistence(timeout: Self.timeout))
        let first = app.buttons["LUMINA"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: Self.timeout))
        let firstFrame = first.frame
        let frames = app.buttons.allElementsBoundByIndex.compactMap { $0.exists ? $0.frame : nil }
        let secondFrame = frames
            .filter { abs($0.midY - firstFrame.midY) < 4 && $0.minX > firstFrame.maxX }
            .min { $0.minX < $1.minX }
        guard let secondFrame else {
            XCTFail("絞り込みの 2 番目の推しのボタンが見つかりません")
            return
        }
        // 推しの背景の写真が描かれたら、UI テストの口の値に `oshiPhoto` が入る。効かなければ押し直す
        let marker = app.descendants(matching: .any)["home.appearance"].firstMatch
        let origin = app.coordinate(withNormalizedOffset: .zero)
        for _ in 0..<3 where !marker.label.contains("oshiPhoto") {
            origin.withOffset(CGVector(dx: secondFrame.midX, dy: secondFrame.midY)).tap()
            let drawn = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "oshiPhoto"), object: marker)
            _ = XCTWaiter().wait(for: [drawn], timeout: 10)
        }
        XCTAssertTrue(marker.label.contains("oshiPhoto"), "ホームの地: \(marker.label)")
        Thread.sleep(forTimeInterval: 2)
        capture("appearance-oshi-home")
    }

    /// 画像でシェア（ライトの外観）。カードの画像を書き出し終えると、シェアのボタンを押せるようになる。
    /// 重い Mac では書き出しに失敗する（「画像を作れませんでした」）ことがあるので、押せるようにならなければ起動し直して 3 回まで開き直す
    @MainActor
    func captureShareCard() {
        for attempt in 1...3 {
            let app = launch(["-colorScheme", "light"])
            let featured = featuredCard(in: app)
            XCTAssertTrue(featured.waitForExistence(timeout: Self.timeout))
            featured.tap()
            let share = app.buttons["eventDetail.share"]
            XCTAssertTrue(share.waitForExistence(timeout: Self.timeout))
            share.tap()
            let button = app.buttons["shareCard.share"]
            XCTAssertTrue(button.waitForExistence(timeout: Self.timeout))
            let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: button)
            _ = XCTWaiter().wait(for: [enabled], timeout: Self.timeout)
            if button.isEnabled {
                // シートが上がりきり、カードの写真が描かれるのを待つ
                Thread.sleep(forTimeInterval: 2)
                capture("share-card")
                return
            }
            print("シェアのカードの画像を作れませんでした（\(attempt) 回目）")
        }
        XCTFail("シェアのカードの画像を作れませんでした")
    }

    /// 着せ替えの設定のトレーのタブ（`background`・`decoration`・`icon`）を選ぶ。選ばれていなければ押し直す。
    @MainActor
    private func selectEditorTab(_ tab: String, in app: XCUIApplication) {
        let button = app.buttons["appearance.tab.\(tab)"]
        XCTAssertTrue(button.waitForExistence(timeout: Self.timeout), tab)
        for _ in 0..<3 where !button.isSelected {
            button.tap()
            _ = button.wait(for: \.isSelected, toEqual: true, timeout: 5)
        }
        XCTAssertTrue(button.isSelected, tab)
    }

    /// 設定のトレー（`appearance.form`。見本の下でスクロールする）の中の `element` が、トレーの見えている範囲に入るまで上へ送る。
    /// 下の端から数 pt だけのぞいている要素も押せる扱いになるので、要素のまん中が範囲に入るまで送る（リポジトリの LEARNINGS.md）。
    @MainActor
    private func revealInTray(_ element: XCUIElement, in app: XCUIApplication) {
        let form = app.descendants(matching: .any)["appearance.form"].firstMatch
        for _ in 0..<4 {
            let visible = form.frame.insetBy(dx: 0, dy: 12)
            if element.isHittable, visible.minY <= element.frame.midY, element.frame.maxY <= visible.maxY {
                return
            }
            let top = form.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.25))
            let bottom = form.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.75))
            bottom.press(forDuration: 0.05, thenDragTo: top, withVelocity: .slow, thenHoldForDuration: 0)
        }
    }

    /// 撮った画面の上に大きく重ねる部分（先頭のカードなど）の位置を、`name` の JSON に残す
    /// （docs/app-store/screenshots/screenshots.html の `callout`。位置はホーム画面のアイコンの位置と同じくポイント）。
    @MainActor
    func attachFrames(_ name: String, _ elements: [String: XCUIElement]) {
        let screen = XCUIScreen.main.screenshot().image.size
        var frames: [String: [String: Double]] = [:]
        for (key, element) in elements where element.exists {
            let frame = element.frame
            frames[key] = ["x": frame.minX, "y": frame.minY, "width": frame.width, "height": frame.height]
        }
        let layout: [String: Any] = ["screen": ["width": screen.width, "height": screen.height], "frames": frames]
        guard let data = try? JSONSerialization.data(withJSONObject: layout, options: [.prettyPrinted, .sortedKeys]) else {
            XCTFail("\(name) を書けませんでした")
            return
        }
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

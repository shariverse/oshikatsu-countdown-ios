//
//  LaunchOptions.swift
//  OshiCon
//

import SwiftUI

/// 起動引数で切り替える動き（UI テスト用）。
///
/// 初回の導線を飛ばすときは `-hasCompletedOnboarding YES` を渡す。導線を通すときなど、アプリの中で書き換わる設定は
/// 環境変数で初期値を渡す（`applyDefaultEnvironment()`）。
nonisolated enum LaunchOptions {
    /// メモリ上のストアで起動する（UI テストで、端末に残ったデータに左右されないようにする）。
    static let inMemoryStoreArgument = "-useInMemoryStore"

    static var usesInMemoryStore: Bool {
        ProcessInfo.processInfo.arguments.contains(inMemoryStoreArgument)
    }

    /// 見本の推しと予定を入れる（App Store 用スクリーンショット）。端末のデータを書き換えないよう、メモリ上のストアのときだけ効く。
    static let sampleDataArgument = "-seedSampleData"

    static var seedsSampleData: Bool {
        usesInMemoryStore && ProcessInfo.processInfo.arguments.contains(sampleDataArgument)
    }

    /// 見本のラベルも入れる（UI テストと PR のスクリーンショット。`SampleData.labels(language:)`）。
    /// App Store 用スクリーンショットのホームの絞り込みが変わらないよう、見本の既定では入れない。見本を入れるときだけ効く。
    static let sampleLabelsArgument = "-seedSampleLabels"

    static var seedsSampleLabels: Bool {
        seedsSampleData && ProcessInfo.processInfo.arguments.contains(sampleLabelsArgument)
    }

    /// 見本の推しに付ける写真を置いたディレクトリを渡す環境変数（App Store 用スクリーンショット。写真は UI テストのバンドルの中）。
    static let sampleOshiPhotosEnvironmentKey = "OSHICON_SAMPLE_OSHI_PHOTOS"

    /// 見本の推しに付ける写真のディレクトリ（`SampleData.attachingPhotos(to:from:library:)`）。見本を入れるときだけ効く。
    static var sampleOshiPhotosDirectory: URL? {
        guard seedsSampleData,
              let path = ProcessInfo.processInfo.environment[sampleOshiPhotosEnvironmentKey],
              !path.isEmpty else {
            return nil
        }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    /// 見本の当日の配信の開始を、今から 40 分ほど先にする（App Store 用スクリーンショット。秒まで数える詳細とライブアクティビティを撮る）。
    /// 見本を入れるときだけ効く（`SampleData.Content.startingStreamSoon(now:calendar:)`）。
    static let sampleStreamSoonArgument = "-sampleStreamStartsSoon"

    static var startsSampleStreamSoon: Bool {
        seedsSampleData && ProcessInfo.processInfo.arguments.contains(sampleStreamSoonArgument)
    }

    /// 推しの一覧のいちばん上（1 位。テーマの色になる）にする見本の推しの役どころ（`-sampleTopOshi singer` のように `SampleData.Role` の生の値を続ける）。
    /// App Store 用スクリーンショットで、推し色のテーマを撮り分ける。見本を入れるときだけ効く。
    static let sampleTopOshiArgument = "-sampleTopOshi"

    static var sampleTopOshi: SampleData.Role? {
        sampleTopOshi(arguments: ProcessInfo.processInfo.arguments, seedsSampleData: seedsSampleData)
    }

    static func sampleTopOshi(arguments: [String], seedsSampleData: Bool) -> SampleData.Role? {
        guard seedsSampleData,
              let index = arguments.firstIndex(of: sampleTopOshiArgument),
              arguments.indices.contains(index + 1) else {
            return nil
        }
        return SampleData.Role(rawValue: arguments[index + 1])
    }

    /// 着せ替え（背景の写真と飾り）を、見本の推しの写真で入れておく（App Store 用スクリーンショット）。
    /// 見本の推しに写真を付けるとき（`sampleOshiPhotosDirectory`）だけ効く。
    static let sampleAppearanceArgument = "-sampleAppearance"

    static var appliesSampleAppearance: Bool {
        sampleOshiPhotosDirectory != nil && ProcessInfo.processInfo.arguments.contains(sampleAppearanceArgument)
    }

    /// 着せ替えの推しごとの背景に、見本の推しの写真を入れておく（`-sampleOshiBackground voice-actor` のように `SampleData.Role` の生の値を続ける。
    /// その役どころの推しの背景を、その推しの写真にする）。スクリーンショットで、推しで絞り込んだホームと予定の詳細を撮る。
    /// 見本を入れ、見本の推しに写真を付けるとき（`sampleOshiPhotosDirectory`）だけ効く。
    static let sampleOshiBackgroundArgument = "-sampleOshiBackground"

    static var sampleOshiBackground: SampleData.Role? {
        sampleOshiBackground(
            arguments: ProcessInfo.processInfo.arguments,
            seedsSampleData: seedsSampleData && sampleOshiPhotosDirectory != nil
        )
    }

    static func sampleOshiBackground(arguments: [String], seedsSampleData: Bool) -> SampleData.Role? {
        guard seedsSampleData,
              let index = arguments.firstIndex(of: sampleOshiBackgroundArgument),
              arguments.indices.contains(index + 1) else {
            return nil
        }
        return SampleData.Role(rawValue: arguments[index + 1])
    }

    /// 着せ替え（`-sampleAppearance`）の飾りの形を変える（`-sampleDecorationShape heart` のように `OshiPhotoDecorationShape` の生の値を続ける）。
    /// スクリーンショットで、形ごとのホームと予定の詳細を撮る。`-sampleAppearance` が効くときだけ効く。
    static let sampleDecorationShapeArgument = "-sampleDecorationShape"
    /// 着せ替え（`-sampleAppearance`）の飾りの並べ方を変える（`-sampleDecorationArrangement scatter` のように `OshiPhotoDecorationArrangement` の生の値を続ける）。
    static let sampleDecorationArrangementArgument = "-sampleDecorationArrangement"

    static var sampleDecorationShape: OshiPhotoDecorationShape? {
        value(after: sampleDecorationShapeArgument, in: ProcessInfo.processInfo.arguments).flatMap(OshiPhotoDecorationShape.init(rawValue:))
    }

    static var sampleDecorationArrangement: OshiPhotoDecorationArrangement? {
        value(after: sampleDecorationArrangementArgument, in: ProcessInfo.processInfo.arguments)
            .flatMap(OshiPhotoDecorationArrangement.init(rawValue:))
    }

    /// 引数 `argument` のすぐ後ろの値。引数が無い・後ろに値が無ければ nil。
    static func value(after argument: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }

    /// 着せ替えのカードの見た目を入れておく（`-sampleCardLook glass` のように `AppearanceCardLook` の生の値を続ける。スクリーンショット）。
    /// メモリ上のストアのときだけ効く（着せ替えの設定は起動のたびに空になる）。
    static let sampleCardLookArgument = "-sampleCardLook"

    static var sampleCardLook: AppearanceCardLook? {
        sampleCardLook(arguments: ProcessInfo.processInfo.arguments)
    }

    static func sampleCardLook(arguments: [String]) -> AppearanceCardLook? {
        guard arguments.contains(inMemoryStoreArgument),
              let index = arguments.firstIndex(of: sampleCardLookArgument),
              arguments.indices.contains(index + 1) else {
            return nil
        }
        return AppearanceCardLook(rawValue: arguments[index + 1])
    }

    /// 着せ替えで、ホームの予定の一覧のカードも透かしておく（スクリーンショット）。メモリ上のストアのときだけ効く。
    static let sampleTranslucentListArgument = "-sampleTranslucentList"

    static var samplesTranslucentList: Bool {
        usesInMemoryStore && ProcessInfo.processInfo.arguments.contains(sampleTranslucentListArgument)
    }

    /// 着せ替えのカードの透け具合を入れておく（`-sampleCardTransparency 1` のように 0〜1 の数を続ける。スクリーンショット）。
    /// メモリ上のストアのときだけ効く。範囲の外の値は、入れるときに範囲に収める（`AppearanceCardStyle`）。
    static let sampleCardTransparencyArgument = "-sampleCardTransparency"

    static var sampleCardTransparency: Double? {
        sampleCardTransparency(arguments: ProcessInfo.processInfo.arguments)
    }

    static func sampleCardTransparency(arguments: [String]) -> Double? {
        guard arguments.contains(inMemoryStoreArgument) else {
            return nil
        }
        return value(after: sampleCardTransparencyArgument, in: arguments).flatMap(Double.init)
    }

    /// メモリ上のストアでも、見本の予定の当日のライブアクティビティを実際に出す（App Store 用スクリーンショット。ロック画面と Dynamic Island を撮る）。
    /// 見本を入れるときだけ効く。見本を入れて、この引数を渡さないときは、前に出したものを終える（ほかの画面に Dynamic Island が写らないように）。
    static let sampleLiveActivityArgument = "-sampleLiveActivity"

    static var showsSampleLiveActivity: Bool {
        seedsSampleData && ProcessInfo.processInfo.arguments.contains(sampleLiveActivityArgument)
    }

    /// 画面の外観を、端末の設定によらずライトかダークに固定する（`-colorScheme light` / `-colorScheme dark`。App Store 用スクリーンショット）。
    /// メモリ上のストアのときだけ効く。
    static let colorSchemeArgument = "-colorScheme"

    static var forcedColorScheme: ColorScheme? {
        forcedColorScheme(arguments: ProcessInfo.processInfo.arguments)
    }

    static func forcedColorScheme(arguments: [String]) -> ColorScheme? {
        guard arguments.contains(inMemoryStoreArgument),
              let index = arguments.firstIndex(of: colorSchemeArgument),
              arguments.indices.contains(index + 1) else {
            return nil
        }
        switch arguments[index + 1] {
        case "light":
            return .light
        case "dark":
            return .dark
        default:
            return nil
        }
    }

    /// 推しの写真を選ぶボタンで、写真ライブラリ（`PhotosPicker`）の代わりにテスト用に生成した画像を選ぶ（UI テスト）。
    /// `PhotosPicker` は別プロセスの画面で UI テストから操作できないため。メモリ上のストアのときだけ効く。
    static let testPhotoArgument = "-useTestPhoto"

    static var usesTestPhoto: Bool {
        usesInMemoryStore && ProcessInfo.processInfo.arguments.contains(testPhotoArgument)
    }

    /// ステッカーの切り抜きで、Vision の代わりに決まった結果を返す偽物（`FixedStickerSubjectDetector`）を使う（UI テスト）。
    /// 引数だけなら被写体が 2 つ見つかる。続けて `noSubject`・`failure` を渡すと、被写体なし・失敗を返す。メモリ上のストアのときだけ効く。
    static let testStickerCutoutArgument = "-useTestStickerCutout"

    static var testStickerCutoutOutcome: FixedStickerSubjectDetector.Outcome? {
        testStickerCutoutOutcome(arguments: ProcessInfo.processInfo.arguments)
    }

    /// 起動引数から、ステッカーの切り抜きの偽物が返す結果を決める。偽物を使わなければ nil。
    static func testStickerCutoutOutcome(arguments: [String]) -> FixedStickerSubjectDetector.Outcome? {
        guard arguments.contains(inMemoryStoreArgument), arguments.contains(testStickerCutoutArgument) else {
            return nil
        }
        return value(after: testStickerCutoutArgument, in: arguments)
            .flatMap(FixedStickerSubjectDetector.Outcome.init(rawValue:)) ?? .subjects
    }

    /// 見本のステッカーを棚に入れておく（`StickerSamples`。UI テスト・スクリーンショット）。続けて `placed` を渡すと、
    /// ホームと予定の詳細の共通の置き方にも置く。メモリ上のストアのときだけ効く。
    static let sampleStickersArgument = "-sampleStickers"

    /// 見本のステッカーの入れ方。入れなければ nil、棚だけなら false、置き方にも置くなら true。
    static var sampleStickersPlaced: Bool? {
        sampleStickersPlaced(arguments: ProcessInfo.processInfo.arguments)
    }

    static func sampleStickersPlaced(arguments: [String]) -> Bool? {
        guard arguments.contains(inMemoryStoreArgument), arguments.contains(sampleStickersArgument) else {
            return nil
        }
        return value(after: sampleStickersArgument, in: arguments) == "placed"
    }

    /// 同梱のステッカー（`BundledSticker`）を棚に入れる。端末のストアでは起動のたびに入れる（まだ入れていないものだけ）。
    /// メモリ上のストア（UI テスト・スクリーンショット）では、棚の枚数を変えないよう、この引数のときだけ入れる。
    static let bundledStickersArgument = "-bundledStickers"

    /// 起動したときに、同梱のステッカーを棚に入れるか。
    static var addsBundledStickers: Bool {
        addsBundledStickers(arguments: ProcessInfo.processInfo.arguments)
    }

    static func addsBundledStickers(arguments: [String]) -> Bool {
        !arguments.contains(inMemoryStoreArgument) || arguments.contains(bundledStickersArgument)
    }

    /// アプリが裏に回ったら、いちばん新しく登録した予定の通知を 2 秒後に出す（UI テストで、通知を押したときの動きを確かめる）。
    /// メモリ上のストアでは予定の通知を予約しないため。メモリ上のストアのときだけ効く。
    static let testReminderArgument = "-scheduleTestReminder"

    static var schedulesTestReminder: Bool {
        usesInMemoryStore && ProcessInfo.processInfo.arguments.contains(testReminderArgument)
    }

    /// 推し活カウントダウン Plus を使える状態で起動する（UI テスト・スクリーンショット）。
    /// メモリ上のストアでは StoreKit に問い合わせず、Plus は使えない状態に固定する（`PlusStore`）。この引数でそれを使える状態に替える。
    /// メモリ上のストアのときだけ効く。
    static let plusUnlockedArgument = "-plusUnlocked"

    /// 推し活カウントダウン Plus を使えない状態で起動する（UI テスト・スクリーンショット）。メモリ上のストアの既定と同じだが、
    /// テストの意図を書くために渡す。`-plusUnlocked` と一緒に渡したときは、こちらを優先する。
    static let plusLockedArgument = "-plusLocked"

    static var unlocksPlus: Bool {
        unlocksPlus(arguments: ProcessInfo.processInfo.arguments)
    }

    /// 起動引数から、メモリ上のストアで Plus を使える状態にするかを決める。
    static func unlocksPlus(arguments: [String]) -> Bool {
        arguments.contains(inMemoryStoreArgument)
            && arguments.contains(plusUnlockedArgument)
            && !arguments.contains(plusLockedArgument)
    }

    /// App Store 版として動かす（App Store 用スクリーンショットと UI テスト）。
    /// DEBUG のビルドは開発版になるので、配るアプリと同じ配り方で確かめるときに渡す（`AppDistributionDetector.live`）。メモリ上のストアのときだけ効く。
    static let appStoreDistributionArgument = "-simulateAppStoreDistribution"

    static var simulatesAppStoreDistribution: Bool {
        usesInMemoryStore && ProcessInfo.processInfo.arguments.contains(appStoreDistributionArgument)
    }

    /// UI テストが環境変数で渡した設定の初期値の、名前の頭（`OSHICON_DEFAULT_hasCompletedOnboarding=NO` など）
    static let defaultEnvironmentPrefix = "OSHICON_DEFAULT_"

    /// UI テストが環境変数で渡した設定の初期値を UserDefaults に書く。メモリ上のストアのときだけ効く。
    ///
    /// 起動引数（`-hasCompletedOnboarding NO`）で渡すと引数のドメインが UserDefaults への書き込みより優先され、
    /// 導線を終えても NO のまま読まれてタブに切り替わらないため、書き換わる設定は環境変数で渡す。
    static func applyDefaultEnvironment(
        _ environment: [String: String] = ProcessInfo.processInfo.environment,
        to defaults: UserDefaults = .standard
    ) {
        guard usesInMemoryStore else {
            return
        }
        for key in AppStorageKey.all {
            if let value = environment[defaultEnvironmentPrefix + key] {
                defaults.set(value == "YES", forKey: key)
            }
        }
        // 文字列の設定は渡された値を書き、渡されなければ既定に戻す（前の UI テストで切り替えた値を、次のテストやスクリーンショットに残さない）
        for key in AppStorageKey.resetStrings {
            if let value = environment[defaultEnvironmentPrefix + key] {
                defaults.set(value, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
    }
}

/// `@AppStorage` に使うキー。値は UserDefaults（`PrivacyInfo.xcprivacy` の CA92.1）に置く。
nonisolated enum AppStorageKey {
    /// 初回の導線を終えた（「あとで」を含む）。保存されるまで、タブの代わりに導線を出す。
    static let hasCompletedOnboarding = "hasCompletedOnboarding"
    /// 終わった予定もホームに表示する（既定は OFF）。
    static let showsPastEvents = "showsPastEvents"
    /// 推しの一覧の見せ方（`OshiListGrouping` の生の値。順位 `rank`・ラベル `label`。既定は順位）。最後に選んだほうを覚える。
    static let oshiListGrouping = "oshiListGrouping"
    /// 予定を通知する（既定は ON）。
    static let remindersEnabled = "remindersEnabled"
    /// 日付で決まる通知（N 日前・前日・当日）を出す時刻。0:00 からの分（既定は 9:00）。
    static let reminderMinutes = "reminderMinutes"
    /// 着せ替え: 背景の写真を地に敷く（既定は ON。`AppearanceSettings`）。
    static let appearanceBackgroundEnabled = "appearanceBackgroundEnabled"
    /// 着せ替え: 地の飾りを推しの丸い写真に替える（既定は OFF）。
    static let appearanceDecorationEnabled = "appearanceDecorationEnabled"
    /// 着せ替え: 背景の写真に掛ける暗幕の濃さ（スライダーの位置 0〜1。`AppearanceBackgroundStyle`。既定は 0.5）。
    static let appearanceBackgroundScrim = "appearanceBackgroundScrim"
    /// 着せ替え: 背景の写真に掛けるぼかしの強さ（スライダーの位置 0〜1。`AppearanceBackgroundStyle`。既定は 0.4）。
    static let appearanceBackgroundBlur = "appearanceBackgroundBlur"
    /// 着せ替え: 前の版（TestFlight）の暗幕とぼかしの強さ（`weak`・`medium`・`strong`）。暗幕とぼかしを書いていないときに読み替えるだけで、書かない。
    static let appearanceIntensity = "appearanceIntensity"
    /// 着せ替え: 背景の写真のファイル名（`OshiPhotoLibrary` の中。選んでいなければ無い）。
    static let appearanceBackgroundPhoto = "appearanceBackgroundPhoto"
    /// 着せ替え: 飾りの濃さ（丸い写真の不透明度。`OshiPhotoDecorationStyle.opacityRange`。既定は 0.4）。
    static let appearanceDecorationOpacity = "appearanceDecorationOpacity"
    /// 着せ替え: 飾りの量（0〜1。`OshiPhotoDecorationLayout`。既定は 0.25）。
    static let appearanceDecorationAmount = "appearanceDecorationAmount"
    /// 着せ替え: 飾りに出さない推しの id（UUID の文字列の配列。既定は空で、すべての推しを出す）。
    static let appearanceDecorationExcludedOshis = "appearanceDecorationExcludedOshis"
    /// 着せ替え: 飾りの形（`OshiPhotoDecorationShape` の生の値。既定は丸 `circle`）。
    static let appearanceDecorationShape = "appearanceDecorationShape"
    /// 着せ替え: 飾りの並べ方（`OshiPhotoDecorationArrangement` の生の値。既定は「ならべる」`grid`）。
    static let appearanceDecorationArrangement = "appearanceDecorationArrangement"
    /// 着せ替え: 推しごとの背景の写真のファイル名（推しの id の UUID の文字列 → `OshiPhotoLibrary` の中のファイル名の辞書。写真を選んだ推しだけ。既定は空）。
    static let appearanceOshiBackgroundPhotos = "appearanceOshiBackgroundPhotos"
    /// 着せ替え: ホーム画面のアプリアイコンの色（`OshiColor` の生の値。`AppIconRule`。既定はピンク）。
    static let appearanceAppIcon = "appearanceAppIcon"
    /// 着せ替え: ホームの先頭の予定のカードの見た目（`AppearanceCardLook` の生の値。`AppearanceCardStyle`。既定は推し色）。
    static let appearanceCardLook = "appearanceCardLook"
    /// 着せ替え: ガラスのカードと透かした一覧のカードの透け具合（スライダーの位置 0〜1。`AppearanceCardStyle`。既定は 0.4）。
    static let appearanceCardTransparency = "appearanceCardTransparency"
    /// 着せ替え: ホームの予定の一覧のカードも透かす（既定は OFF。`AppearanceCardStyle`）。
    static let appearanceCardListTranslucent = "appearanceCardListTranslucent"
    /// 着せ替え: 作ったステッカーの棚（`ShelfSticker` の配列の JSON。`StickerSettingsCoding`。既定は空）。
    static let appearanceStickerShelf = "appearanceStickerShelf"
    /// 着せ替え: ステッカーの置き方（画面 × 共通・推しごとの、置いたステッカーの JSON。`StickerSettingsCoding`。既定は空）。
    static let appearanceStickerPlacements = "appearanceStickerPlacements"
    /// 着せ替え: 棚に入れた同梱のステッカー（`BundledSticker.id` の配列。棚から消しても残し、入れ直さない。既定は空）。
    static let appearanceBundledStickers = "appearanceBundledStickers"
    /// ステッカーを置く画面で、2 本指の操作の案内を出した（初めてのときだけ出す。既定は OFF）。
    static let stickerGestureHintShown = "stickerGestureHintShown"

    /// そのタイミングの通知を出す（既定は ON）。
    static func reminderTiming(_ timing: ReminderTiming) -> String {
        "reminderTiming.\(timing.rawValue)"
    }

    /// UI テストが初期値を渡せるキー。どれも Bool（`LaunchOptions.applyDefaultEnvironment()`）
    static let all = [hasCompletedOnboarding, showsPastEvents, remindersEnabled]

    /// UI テストが初期値を渡せる文字列のキー。渡さなければ、メモリ上のストアで起動するたびに既定に戻す（`LaunchOptions.applyDefaultEnvironment()`）
    static let resetStrings = [oshiListGrouping]
}

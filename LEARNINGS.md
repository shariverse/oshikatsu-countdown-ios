# LEARNINGS — oshikatsu-countdown-ios の知見

このリポジトリだけで通じる知見を溜める。全リポジトリ共通の知見は `~/.agents/LEARNINGS.md` に書く。

- PC 固有の値（ローカルパス・Simulator の UDID・ユーザー名）と秘密情報は書かない
- 1 項目 = 1 つの箇条書き。見出しの下に追記し、日付（YYYY-MM-DD）を括弧で添える

## 文言（Localizable.xcstrings）

- `Shared/Resources/Localizable.xcstrings` は、1 か所だけ項目を 1 行に詰めて書いている（「推し活カウントダウン Plus」）。スクリプトで文言を足すときに JSON として読み込んで `json.dump` で書き直すと、その項目まで展開されて差分が出る。新しい項目は、既存の書き方（2 スペースの字下げ・`"key" : value`）のテキストとして、並びの位置に差し込む（2026-11-23）

## Swift の分離（既定が MainActor）

- 自作の `Shape` / `InsettableShape` には `nonisolated` を付ける。アプリのターゲットは既定がメインアクターなので、付けないと Xcode 27.1 で `conformance of '…' to protocol 'Shape' crosses into main actor-isolated code` のエラーになる（Xcode 26.6 では警告も出ずに通るので、CI では気づけない）（2026-11-26）

## PR 用のスクリーンショット

- 見本のデータの画面は、UI テストを書かなくても Simulator に入れたアプリを起動引数で開いて撮れる。
  `SIMCTL_CHILD_OSHICON_SAMPLE_OSHI_PHOTOS=<リポジトリ>/OshiConUITests/SampleOshiPhotos xcrun simctl launch <udid> jp.shilokuma.OshiCon -useInMemoryStore -seedSampleData -hasCompletedOnboarding YES -colorScheme dark -AppleLanguages "(ja)" -AppleLocale ja_JP`
  （`-sampleStreamStartsSoon` で当日の配信が 40 分ほど先になり、当日の開始の前の詳細を撮れる）。文字の大きさは `xcrun simctl ui <udid> content_size accessibility-extra-large` で変える。
  Before は、変更の前にビルドした `.app` を別の場所に写しておいて入れ直す（2026-11-26）

- 着せ替えのアプリアイコン（`setAlternateIconName`）は、メモリ上のストアではシステムの API を呼ばない（`InMemoryAppIconSwitcher`）。ホーム画面のアイコンが替わるところとシステムの知らせを撮るときは、
  `AppIconSynchronizer.forLaunch` を一時的にシステムの係（`SystemAppIconSwitcher`）にして `-useInMemoryStore -plusUnlocked` で起動し、UI テストから springboard の知らせ（`springboard.alerts.buttons`）を押してからホームボタンで出て撮る（一時的な変更はコミットしない）。
  iOS 26.5 の Simulator では、`simctl ui <udid> appearance dark` にしても、ホーム画面のアイコンはライトの見え方のままだった（ダークのアイコンは `ictool` の書き出しで見る）（2026-11-26）
- iPad の Simulator では、メインの画面がタブバーではなくサイドバー（`NavigationSplitView`）なので、UI テストの `selectTab(_:)` は使えない。サイドバーの行（`staticTexts["設定"]`）を押す（2026-11-26）

## App Store 用スクリーンショット

- `xcrun simctl status_bar --time 9:41` はロック画面の時計にも効き、日付が「1 月 1 日（土）」になる。ISO 8601 で日時を渡しても（受け付けるのは小数の秒と `Z` の付いた `date -u +%Y-%m-%dT%H:%M:%S.000Z` の形だけ）、iOS 27 のロック画面の日付は 1 月 1 日のままだったので、ロック画面を撮るなら `--time` は上書きしない。ステータスバーの「Carrier」は `--operatorName ""` で消える（2026-11-24）
- iOS 27 の Simulator は、アプリのライブアクティビティを初めて出すとき、ロック画面のライブアクティビティの上で許可を求める（許可するまで Dynamic Island に出ない）。UI テストでは、画面の下半分で横に並んだボタンの右を押す。iOS 27 の新しい Simulator は、ホーム画面に既定のウィジェット（マップ・カレンダー）や「Apple Intelligence の準備ができました」の通知が出ることがある（2026-11-24）
- iOS 27.0 の Simulator（新しく作ったもの・重い Mac）で、`UNUserNotificationCenter.notificationSettings()` が返らず（ログは `Getting notification settings (async)` で止まる）、通知の許可も求められず通知も出せないことがあった。スクリーンショットの通知は、実物を出さず `ReminderContent` の文面から描き出して重ねている（2026-11-24）
- UI テストでロック中に `XCUIApplication.launch()` すると、アプリはロック画面の裏で起動して前面に来ない（通知の許可も求められない）。ロック画面を撮ったら、ホームボタンを押してロックを解いてから次に進む。解くと前のアプリに戻るので、ホーム画面を撮るならもう 1 回ホームボタンを押す（2026-11-24）
- 手元の Mac が重い（load average が 100 を超える）とき、Xcode 26.6 と iOS 26.5 の新しい Simulator で、UI テストのランナーも Unit テストのホストも起動されず、`The test runner hung before establishing connection` で止まることがあった。Xcode 27.1（`DEVELOPER_DIR=/Applications/Xcode-27.1.app/Contents/Developer`）と iOS 27.0 の Simulator では流れた。iOS 27.1 のランタイムで作れるのは iPhone Duo だけ（2026-11-24）
- iPhone Duo（iOS 27.1 の Simulator、外側の画面）は、`XCUIDevice` のボタンがホームとアクションだけで（`hasHardwareButton:` で確かめた）、`pressLockButton` もホームボタンも効かない。ホーム画面へは下の端から速く払うスワイプ（`press(forDuration:thenDragTo:withVelocity: .fast, thenHoldForDuration: 0)`）で戻る。ゆっくり払うと App スイッチャーが出る。ホーム画面の `springboard.icons` には、ほかのページの縮んだアイコンや右側のドックのアイコンも入る（2026-11-25）
- iOS 26 の iPad の Simulator は、ホーム画面の 1 ページ目に既定のウィジェット（ニュース・リマインダー・カレンダー）がある。ニュースのウィジェットは、実在の記事の見出し・媒体名・写真を出すので、そのまま App Store のスクリーンショットに写さない。`springboard.icons` では、どの言語でもラベルが「News」の大きい枠（ラベルのぶん縦に長い）として入る（2026-11-25）
- iOS 26 の iPad で、ロック画面にライブアクティビティを出してからホーム画面に出てロックし直すと、まれに帯が消えていた（14 言語のうち 1 つ）。ロック画面の帯の中身は springboard の `activity-content-view` の要素として見えるので、撮る前に確かめる（帯を包む `ListCell` は何も出ていないロック画面にもある）。iOS 27.0 の iPad の Simulator では、ライブアクティビティがロック画面に出なかった（2026-11-25）
- ロック画面は、まれに壁紙が暗くなっていく途中の状態で写る（1.3.0 の iPad 13 inch の 14 言語で、ほとんど黒いものと半分ほど暗いものが 1 枚ずつ。時計とライブアクティビティの帯は明るいまま）。どの操作で起きるかは手元で再現できなかった。画面の高さの 35%〜80% の明るさ（sRGB の 0.299R + 0.587G + 0.114B の平均）で見分けられる: 普段は 62〜82（iPhone 6.9・6.1 inch と iPad 13 inch の既定の壁紙）、暗いものは 7 と 34（2026-11-25）
- iOS 27.0 の iPhone の Simulator は、既定の壁紙（濃い紺）そのものが暗く、ロック画面の壁紙の部分の明るさが 35.7 で、上の見分け方の下限（45）を下回る。暗くなる途中なら撮るたびに明るさが変わるので、ロックし直しても同じ明るさなら残す（`LockScreenWallpaper.isSettled`）（2026-11-29）
- iOS 27.0 の iPhone の Simulator（Xcode 27.1）で、ホーム画面のアイコンを `springboard.icons.allElementsBoundByIndex` で 1 つずつ読むと、26 番目のアイコンを引き直せず `Failed to get matching snapshot` で毎回落ちた。`springboard.snapshot()` から `.icon` の要素を 1 回で集めると読めた。同じく、押すと並びが変わる一覧のボタン（ホームの推しの絞り込み）を `allElementsBoundByIndex` で引いたまま押した後に読み直すと落ちるので、位置を先に控えて座標で押す（2026-11-29）

## UI テスト

- iOS 26 のスライダーは、つまみが指に遅れて付いてくる。`adjust(toNormalizedSliderPosition:)` は速く引いてすぐ指を離すので、遅い CI の Simulator では途中（75〜95%）で止まる。途中から `adjust` で引き直しても、短く速いドラッグにつまみは付いてこず、右へ引き直した指は iOS 26 の「画面のどこからでも戻れるスワイプ」として効いて前の画面に戻る。つまみを押さえてゆっくり引き、端で止めてから離す（`press(forDuration:thenDragTo:withVelocity:thenHoldForDuration:)`）と、負荷をかけても端まで届く。つまみのまん中は、スライダーの両端から 19pt ほど内側を動く（2026-11-26）
- 一覧の並べ替えのドラッグも、着いた先で止めてから離す。着いてすぐ離すと、遅い CI の Simulator では、ほかの行がよける前に落ちて 1 つ手前の順位に入る（2026-11-26）
- 遅い CI の Simulator（起動した直後は特に）では、`tap()` が効かないことがある（タブバーは選択の印が動きかけて元のタブに戻り、スイッチは何も起きない）。手元では負荷をかけても再現しなかった。タブとスイッチは `OshiConUITests/UITestSupport.swift` の `selectTab(_:)`・`setSwitch(to:)` で押す（効いたことを確かめ、効いていなければ押し直す）（2026-11-26）
- 遅い Simulator では、`XCTWaiter` の待ちが、条件を満たしているのに時間切れで返ることがある（要素の読み取り 1 回に数秒かかるため）。待ちの結果ではなく、待った後に読んだ値で確かめる（2026-11-26）
- CI で落ちた UI テストは、成果物の `TestResults.xcresult` を取ってきて `xcrun xcresulttool get test-results activities --path <xcresult> --test-id '<クラス>/<テスト>()'` で落ちる直前の操作を、`xcrun xcresulttool export attachments` で録画・押した座標（`Synthesized Event` の plist）・画面の階層を読める。`gh api …/jobs/<id>/logs` は空で返るので、ログは `gh run view <id> --log` で取る（2026-11-26）
- 手元（macOS 27）の Xcode 26.6 では、負荷が低くても、iOS 26.5 の新しい Simulator で UI テストのランナーが `The test runner hung before establishing connection` で起動しなかった。Xcode 27.1（`DEVELOPER_DIR`）でビルドして同じ iOS 26.5 の Simulator に流すと、CI と同じ OS で確かめられる（2026-11-26）
- UI テストまで流す Build は「Build and test」だけで 55〜60 分かかるようになり、ジョブの上限の 60 分に届いて `cancelled` になったので、上限を 90 分にした（#405）。時間切れで取り消されたら、`gh run view <id> --json jobs` で「Build and test」が `success` かを見てから流し直す。
  PR のイベントの実行は PR とベースを合わせたコミットのワークフローを使い、流し直しても同じコミットのまま。ベースでワークフローを直した後は、流し直しではなく PR を閉じて開き直す（`reopened` で UI テストまで流れる）。
  macOS のランナーの空きが無いときは、手順を 1 つも始めずに 15 分で `cancelled` になる（注記は `The job was not acquired by Runner of type hosted even after multiple attempts`。`gh api …/check-runs/<id>/annotations` で読める）。その間はほかのブランチの実行も同じように落ちるので、流し直しても続けて落ちる（2026-12-02）

- `fullScreenCover` を出している間も、下の画面の要素は UI テストの階層に残る。全画面の中に下の画面と同じ部品を置くと、同じ identifier が 2 つ見つかって `tap()` が `Multiple matching elements found` で落ちる。全画面の中の部品は identifier を分ける（着せ替えの全画面の試着の切り替えは `appearance.tryOn.previewKind.*`）（2026-11-26）
- 横に送る `ScrollView` に `accessibilityElement(children: .ignore)` を付けると、UI テストから見える要素の `frame` が、画面の外まで続く中身の幅になる（見本が画面の中にあるかを `frame` で確かめられない）。見えている範囲に重ねた透明な面に、読み上げの名前・値・identifier を付ける（2026-11-26）
- スクロールする領域の下の端から数 pt だけのぞいている要素も、`isHittable` は true になる（見えている部分のまん中で判定される）。その要素のまん中や右端を座標で押すと、画面の外を押して何も起きない（着せ替えのトレーの推しごとの切り替えで、スイッチが切り替わらずに落ちた）。押す前に、要素の `frame.midY` がスクロールする領域の `frame` の中に入るまで送る（`AppearanceUITestCase.reveal`）（2026-11-26）

## SwiftUI

- タブバーを隠す `toolbar(.hidden, for: .tabBar)`（`hidesTabBar()`）は、その画面の `toolbar { }` と `fullScreenCover` より後（いちばん外側）に付ける。着せ替えの画面で `navigationBarTitleDisplayMode` の直後に付けたら、iOS 26.5 の Simulator でタブバーが出たままだった（2026-11-26）
- iOS 18 の `toolbar(removing: .title)` は、`NavigationStack` の最初の画面を別の画面に替えても（同じスタックの根の画面を入れ替えても）外したまま残り、替えた後の画面のタイトルがバーに出ない（iPad の右の列で、ホームから推し・設定に替えたとき。#361）。
  iOS 17 と同じく `.principal` の見えない要素でタイトルを置き換えると出る。iOS 26 では残らない。外したタイトルも読み上げ用に UI テストの階層には残るので、`navigationBars["…"]` やバーの `staticTexts` の有無では見分けられない（画面を撮って確かめる）（2026-11-29）
- `scrollPosition(id:)` で止めた横の `ScrollView` は、回転で中身の大きさが変わると、スクロールの位置が前の大きさのまま残り、選んでいる要素がまん中からずれる（縦向きと横向きで見本の大きさが変わる iPhone で起きた）。大きさが変わった後に `ScrollViewReader` の `scrollTo(_:anchor:)` で送り直す（2026-11-26）
- `ignoresSafeArea()` で広げた `GeometryReader` の `safeAreaInsets` は 0 になる。安全領域の幅が要るときは、広げる前の `GeometryReader` で測り、中身だけを `ignoresSafeArea()` で広げる（着せ替えの全画面の試着）（2026-11-26）
- `ViewThatFits` は、中の候補の理想の幅が収まるかで候補を選ぶが、選んだ `HStack` は中の文字に残りの幅を等分に配ってから大きさを決める。そのため、2 つの文字の幅の合計が収まっていても、片方が自分の幅より狭くされて折れることがある（推しの一覧の「最推し！」のリボンが、幅 393pt 以下の iPhone で「最推 / し！」になった。#362）。
  横に並べる候補の中で、縮めたくない文字に `.fixedSize()` を付ける（`ViewThatFits` がその候補を選ぶのは合計が収まるときだけなので、はみ出さない）（2026-11-29）

## App Store Connect への提出

- ワークフロー「App Store Metadata」で新しく足した言語（1.3.0 の en-GB・es-MX）は、サポート URL（バージョンのページ）とプライバシーポリシー URL（「アプリのプライバシー」のページ）が空のままで、「審査用に追加」で止められる。ワークフローはこの 2 つを入れないので、言語を足したら画面でほかの言語と同じ URL を入れる（2026-11-25）
- 最初の自動更新サブスクリプションを出すときは、サブスクリプション（月額・年額）と買い切りのほかに、サブスクリプショングループ（OshiCon Plus）のページの「審査用に追加」でグループも同じ下書きに入れる。入れないと下書きに「自動更新サブスクリプションは、サブスクリプショングループとともに提出する必要があります」と出て「審査へ提出」が押せない（2026-11-25）
- `develop` へのマージのたびに TestFlight にビルドが上がる（`upload.yml`）。古いビルドを選んだまま「審査用に追加」を押すと「新しいビルドが使用可能」（キャンセル / 提出）が出るので、キャンセルして最新のビルドを選び直してから追加する。提出の直前に `develop` へマージすると、新しいビルドがまた増える（2026-11-25）
- 提出物の下書きに入れたバージョンは「審査準備完了」（API の `READY_FOR_REVIEW`）になり、API でスクリーンショットを消せず（HTTP 409「Can't Delete Screenshot while Ready For Review」）、画面でもビルドを選び直せない。差し替えるときは、下書きのパネルで iOS アプリの項目の赤い印を押してバージョンを外し（課金の項目は下書きに残る）、登録が終わったら「審査用に追加」し直す（2026-11-25）

## 古い OS（iOS 17・18）

- iOS 17 の SwiftData は、削除を含む保存に失敗した後の `context.rollback()` で止まる（`EXC_BREAKPOINT`。#382）。推し・予定・ラベルのどれの削除でも、関係の有無にかかわらず起きる（付け外し・名前の変更・並べ替え・追加の取り消しは止まらない）。書き込める設定のストアでも、ファイルに書けない・削除の規則（`.deny`）などで保存に失敗すると止まる。読み取り専用（`allowsSave: false`）のストアでは、保存せずに取り消しても止まる。18.6・26.5 では止まらない。
  `UndoManager` の `undo()` で戻すと止まらないが、関係（予定の推し）が戻らない。別の context だけで消すと、元の context には消えたことが届かず、残ったモデルを読むと止まる。
  iOS 17 では「別の context で消して保存できてから、元の context でも同じモデルを消して保存する」と止まらない（ストアに無い行を消す保存は通る）。ただし iOS 18 からは、この形だと元の context の保存で `backing data could no longer be found` で止まるので、iOS 17 だけに使う（`OshiConStore.deleteAndSave`）（2026-12-01）
- iOS 27.2 の SwiftData は、保存に失敗して `rollback()` した後、読み直していない多対多の関係（推しとラベル）に触れる変更がまた失敗すると、2 回目の `rollback()` で止まる（`Could not cast value of type 'DefaultStoreSnapshotValueFuture' to 'Array<…>'`）。1 回だけの失敗や、間で関係を読んだときは止まらない。
  消す前に関係を読むだけでは、操作の組み合わせによってまだ止まった。`OshiConStore.performChanges(_:)` で、取り消した直後に関係を読み直して防ぐ。CI は iOS 26 なので、iOS 27 の Simulator でも `OshiConStoreDeletionTests` を流す（2026-12-27）
- iOS 27 で止まるのは、多対多の関係に反対の側から続けて触れて失敗したとき（推しの削除 → ラベルの削除、ラベルの削除 → 推しの削除）。同じ側の削除を続けて失敗したとき・1 対多（推しと予定）・付け外しだけ・名前の変更では止まらなかった（iOS 27.1 の Simulator）。
  iOS 18.6・26.5 の SwiftData は別の不具合があり、削除の保存に失敗して `rollback()` した直後の最初の読み込みで、消そうとしたモデルを返さない（2 回目からは返す。27.1 では起きない）。予定の詳細（`@Query(filter:)`）が消せなかったのに閉じ、削除をやり直すと「見つからない」として投げずに戻っていた（#426）。
  取り消した直後に読み直す（`performChanges(_:)`）と、どちらも起きない。CI の iOS 26 では後者を `OshiConStoreDeletionTests` で確かめる。画面で試すときは、見本を入れたファイルのストアを読み取り専用にして開く口を、コミットしない形で一時的に足すと再現できる（2026-12-27）
- CI の Build は iOS 26 の Simulator でしか流れないので、iOS 17・18 でだけ起きる不具合に気づけない。1.2.0 から、iOS 17 では起動した直後に dyld が止めていた（#330）。Xcode 26.6 の SDK が `ActivityStyle` を `@available(iOS 16.1, *)` と宣言している（実際は iOS 18 から）ため、`#available(iOS 26.0, *)` の中で `.standard` を使っても強いリンクになる。ActivityKit を `-weak_framework` にして直した。新しい OS の API を使ったら、iOS 17.5 の Simulator（`xcodebuild -downloadPlatform iOS -buildVersion 17.5`）で起動を確かめ、`xcrun nm -m` で `(undefined) external`（weak でない）の記号に古い OS に無いものが無いかを見る（2026-11-26）
- iOS 17・18 の iPad の縦向きでは、`NavigationSplitView` のサイドバーは右の列に重ねて出て（`UISplitViewController` の `oneOverSecondary`）、サイドバーの `List` で選んでも閉じない。
  閉じないまま右の列の行を押すと、最初のひと押しはサイドバーを閉じるだけになる（#339。iOS 26 の iPad は縦向きでも並べて出すか自分で閉じるので起きない）。
  行を `NavigationLink(value:)` にする・選択を `@State` に結ぶ・サイドバーの列で `dismiss` を呼ぶ、のどれでも閉じなかった。`NavigationSplitView(columnVisibility:)` の Binding を持つと、
  縦向きで閉じた後に横向きにしてもサイドバーが隠れたままになる。サイドバーの背景の UIView から `splitViewController` を引き、重ねているときだけ `hide(.primary)` する（`SidebarOverlayDismissal`）（2026-11-29）
- iOS 17.5 の Simulator には、`mcp__Claude_Code_iOS_Simulator__control` のタップが届かない（画面が変わらない。18.6 には届く）。17.5 の操作は UI テストで行う。
  手元の Xcode 26.6 のテストのランナーが Simulator につながらないときは、Xcode 26.6 で `build-for-testing` し、Xcode 27.1（`DEVELOPER_DIR`）の `xcodebuild test-without-building -xctestrun <.xctestrun>` で流すと、出荷と同じ道具で作ったアプリを iOS 17.5・18.6 でテストできる（2026-11-29）
- iOS 17 の `scrollPosition(id:)` は、`scrollTargetLayout()` を付けた並びが `HStack`（遅延でない並び）だと、スワイプで送っても Binding に位置を書き戻さない（値を変えて送るほうは効く）。iOS 18 からは書き戻す。
  `LazyHStack` にすると iOS 17.5 でも書き戻した（着せ替えの見本の舞台。#360）。get/set の Binding か `@State` か、`contentMargins` と `safeAreaPadding`、`scrollClipDisabled`・`scrollTransition`・`offset`・`accessibilityHidden` は関係なかった（2026-11-29）

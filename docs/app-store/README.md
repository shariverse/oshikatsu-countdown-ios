# App Store 公開用の文面（下書き）

推し活カウントダウン iOS 版（OshiCon）を App Store で公開するときに使う文面の下書きです。
ループ（epic/mvp）が仕様（Android 版の SPEC）とアプリの実装から書きました。**公開・登録の前に、人間が中身を確かめてください。**

| ファイル | 中身 | 使う場所 |
| --- | --- | --- |
| [metadata/](metadata/) | 言語ごと（14 言語）のアプリ名・サブタイトル・プロモーションテキスト・説明文・キーワード | App Store Connect の「App 情報」「App Store」タブ（言語ごと） |
| [listing.md](listing.md) | 掲載文のファイルの一覧と書き方・マーケティング URL（全言語で共通）・カテゴリ・年齢制限・スクリーンショット | App Store Connect の「App 情報」「App Store」タブ |
| [privacy-policy.md](privacy-policy.md) | プライバシーポリシー | 公開した URL を「App 情報」のプライバシーポリシー URL に入れる |
| [support.md](support.md) | サポートページ（よくある質問・お問い合わせ） | 公開した URL を「App Store」タブのサポート URL に入れる |
| [app-privacy.md](app-privacy.md) | 「App のプライバシー」の回答案と、輸出コンプライアンス | App Store Connect の「App のプライバシー」 |
| [whats-new/](whats-new/) | バージョンごと（`<バージョン>.md`）の、言語ごと（14 言語）の「このバージョンの新機能」 | App Store Connect の「App Store」タブ（言語ごと）の「このバージョンの新機能」 |
| [review-notes.md](review-notes.md) | 審査用メモ（審査員への説明。日本語版と英語版） | App Store Connect の「App Review に関する情報」のメモ |
| [screenshots/](screenshots/) | App Store 用スクリーンショット 10 枚の見出し（`copy.js`。14 言語）と、撮った画面に見出し・地・端末の枠を付ける HTML（`screenshots.html`） | `scripts/app-store-screenshots.sh` が書き出し、ワークフロー「App Store Metadata」が登録する（撮り方は [screenshots/README.md](screenshots/README.md)） |
| [sample-oshi-photos.md](sample-oshi-photos.md) | App Store 用スクリーンショットの見本の推しの写真（フリー素材）の出典・ライセンス・置き場所 | スクリーンショットとクリエイティブアセット（`AppStoreScreenshotTests`） |
| [in-app-purchases.json](in-app-purchases.json) | 課金の商品（推し活カウントダウン Plus の月額・年額・買い切り）の productId・価格・14 言語の表示名と説明 | ワークフロー「App Store In-App Purchases」で App Store Connect の「サブスクリプション」「App 内課金」に登録する（[in-app-purchases.md](in-app-purchases.md)） |
| [metadata-workflow.md](metadata-workflow.md) | 掲載文・新機能・審査用メモ・スクリーンショット・クリエイティブアセットを App Store Connect に登録するワークフロー「App Store Metadata」の使い方 | Actions タブから手動で実行する |
| [in-app-purchases.md](in-app-purchases.md) | 課金の商品を登録するワークフロー「App Store In-App Purchases」の使い方と、手元での課金の確かめ方（StoreKit Configuration） | Actions タブから手動で実行する・Xcode の Simulator で試す |

## 決まっていないこと（人間が決める）

アプリ名は「推し活カウントダウン」に決まった（Discussion #58。ホーム画面の表示名は「推し活カウント」のまま）。App Store のアプリ名は、その後ろに検索の語を足している（#413。[metadata/ja.md](metadata/ja.md)）。App Store Connect で名前が空いているかは、登録するときに人間が確かめる。

- **サポートページをどこに公開するか**。下書きの `{{…}}` を埋めてから公開する
  - プライバシーポリシーは https://shilokuma.jp/privacy/oshikatsu-countdown/ に公開している（shilokuma-inc/shilokuma-web の `privacy/oshikatsu-countdown/`）。
    公開しているページの文面と [privacy-policy.md](privacy-policy.md) の下書きは別に書いてあるので、中身を変えたら公開しているページも直す。課金画面のリンク（`PlusLegalLink.privacyPolicy`）もこの URL
- 提供者名・お問い合わせ先のメールアドレス（[privacy-policy.md](privacy-policy.md)・[support.md](support.md) の `{{…}}`）
- 価格と配信国、年齢制限の回答（[listing.md](listing.md) に案を書いた）

## 書くときに守ったこと

- App Store の掲載文（[metadata/](metadata/)）は 14 言語（en を既定に、en-GB, ja, zh-Hans, zh-Hant, ko, fr, de, es, es-MX, pt-BR, it, th, id）。直訳せず、その言語の推し活のファンに自然な言い方にする。審査用メモは日本語と英語。それ以外の文面（プライバシーポリシー・サポートページなど）は日本語だけ
  - en-GB（英国）と es-MX（メキシコ・中南米）は、ストアの掲載だけの言語。アプリの訳は持たず、アプリは en・es で出る（[languages.json](languages.json) の `appleLocale` で、スクリーンショットの日付や数字の書き方だけ英国・メキシコになる）。
    文面は en・es をもとに、en-GB は英国のつづり（colour・favourite・cancelled）と言い方（gig）、es-MX は中南米の言い方（cuenta regresiva・agregar・computadora）と iOS の呼び名（Actividad en vivo・Configuración）に直す。アプリの画面・機能の名前は、アプリの訳（en・es）のままにする。
    en-GB の掲載は米国と日本を除くほとんどの国の検索に効き、en と同時に効く国は無い。es-MX と es も同時に効く国は無い。なので、語は en・es と分けず、その掲載が効く国の検索で選ぶ（下の「検索の語」）
  - 言語を足すと、掲載文・whats-new の見出し・クリエイティブ（[creative/creative.html](creative/creative.html) の文言）・課金の商品の表示名（[in-app-purchases.json](in-app-purchases.json) と `Configs/OshiCon.storekit`）が、その言語ぶん要る（無いとワークフローが止まる）
- アプリにない機能（広告・検索・カレンダー・iCloud 同期など）を書かない
  - シェアと Plus は 1.3.0 で入ったので、1.3.0 から掲載文（説明文・プロモーションテキスト）と whats-new に書いている。1.3.0 より前の版の掲載文を登録し直すときは、Plus とシェアの段落を外す
  - 1.4.0 の推し活らしい見た目（ホーム・予定の詳細・推しの一覧）と Plus の着せ替えの拡充は、1.4.0 から掲載文と whats-new に書いている。飾りの形と並べ方（#357）・カードの見た目（#356）も 1.4.0 に入った。選択肢の名前は、アプリの画面と同じ語にしている（[whats-new/1.4.0.md](whats-new/1.4.0.md) の冒頭）
  - Plus を書くときは、有料と分かるように「（有料）」を付け（審査ガイドライン 2.3.2）、今ある無料の機能（数える・ウィジェット・通知・ロック画面・ライブアクティビティ・シェア）はこれからも無料と書く。
    説明文には、自動更新・無料のお試しのあとの課金・解約の方法（3.1.2）と、利用規約（Apple の標準 EULA）・プライバシーポリシーの URL を全言語で載せる。価格の数字はどこにも書かない（国で変わる。アプリ名・サブタイトルは 2.3.7）
  - Plus の入口は `PlusEntryPolicy.showsEntry(in:)` が App Store 版で出すようにしてから、Plus を書いた掲載文を登録する（入口が無いのに説明文に書くと、審査で機能が見つからない）
  - 課金の仕組み（StoreKit）はアプリに入っているので、プライバシーポリシー・App のプライバシーには購入の扱いを書く（Plus を買える版より前に公開しても、購入しなければ当てはまらない書き方にする）
  - 審査用メモの Plus の段落は、Plus の入口を App Store 版で出す版（1.3.0）を審査に出すときのもの。それより前の版で出すときは外す（[review-notes.md](review-notes.md) の冒頭）
- 検索の語（ASO。#413 で 14 言語を見直した。語を選んだ根拠（2026-12 の検索の結果）は各言語のファイルに書いた）
  - アプリ名は先頭（推し活カウントダウン・Oshi Countdown・追星倒计时・推活倒數・최애 디데이）を変えず、後ろに検索される語を入れる（アプリ名は検索でいちばん重い欄）。ja の先頭の「推し活カウントダウン」は Discussion #58 の決定。
    サブタイトル（30 文字）とキーワード（100 文字）も使い切る。アプリ名・サブタイトルに入れた語はキーワードから外す
  - 実在のアーティスト名・競合のアプリ名・"app"・"free"・価格は入れない（2.3.7）。アプリに無い機能を連想させる語（当落・チケット・カレンダーなど）も入れない。英語圏では "oshi" がほとんど検索されないので、英語は Kpop・idol・bias・concert・D-day の語で取る
  - ストアの国ごとに、検索に効く掲載の言語が決まっている（Apple の [App Store localizations](https://developer.apple.com/help/app-store-connect/reference/app-store-localizations)。追加の言語のキーワードもその国の検索に効く）。このアプリの掲載で効くのは:
    - 米国: en・zh-Hans・zh-Hant・fr・ko・pt-BR・es-MX / 日本: ja・en / 英国・フィリピン: en-GB
    - 中国: zh-Hans・en-GB / 台湾・香港: zh-Hant・en-GB / 韓国: ko・en-GB / タイ・インドネシア・シンガポール: en-GB（既定の言語）と th・id・zh-Hans
    - ドイツ・フランス・イタリア: de・fr・it と en-GB / スペイン: es・en-GB / メキシコ: es-MX・en-GB / ブラジル: pt-BR・en-GB
    - カナダ（en-CA・fr-CA）・オーストラリア（en-AU・en-GB）は、en-CA・fr-CA・en-AU の掲載を持たない
  - en-GB は米国と日本を除くほとんどの国で 2 つ目の欄になるので、各国のファンが英字で打つ語（dday・tpop・jpop・anime など）を集める。現地の言語の欄から英字の語を外し、現地の語に回す。
    ただし、言語をまたいで語は組み合わさらない（AppTweak・MobileAction の観測）ので、現地の語と組み合わせて検索される kpop・bias は現地の欄にも残す
  - 新しいアプリで評価の少ないうちは、広い語（countdown・倒数日・디데이 など）では上位に出ない。推し活の細かい組み合わせ（推し 秒読み・ultah bias・최애 생일 など）で取る
- データは端末の中だけ・通信しない、という実装と食い違うことを書かない。端末のバックアップ（iCloud・パソコン）には含まれることは、設定画面の説明と同じく書く

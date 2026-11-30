# 審査用メモ（下書き）

App Store Connect の「App Review に関する情報」→「メモ」に貼る。デモ用のアカウントは不要（ログインが無い）。

推し活カウントダウン Plus（App 内課金）の段落と確認の手順の 7 は、Plus の入口を App Store 版で出すバージョン（1.3.0）を、課金の商品と一緒に審査に出すときのもの。
それより前のバージョン（App Store 版では課金画面の入口を出さない）を審査に出すときは、この 2 か所を外し、「課金・広告はありません。」に戻して登録する。
3 つの商品の productId・期間・お試しは [in-app-purchases.json](in-app-purchases.json) と同じにする。

確認の手順の 9（着せ替えの画面）は 1.4.0 で足した。飾り（形と並べ方）とカードの選択肢の名前は、アプリの画面と同じ語にしている（英語版は Grid・Scatter など）。
アイコンの色を替えると iOS が必ず知らせ（OK だけの表示）を出すので、審査で不具合と取られないよう手順に書いた。

確認の手順の 3 の後半（推しの人数の上限）と Plus の段落の「6 人目からの推しの登録」は、1.4.0 で無料で登録できる推しを 5 人までにした（#371）ので足した。
アラートの題とボタンの名前は、アプリの文言（「無料で登録できる推しは 5 人までです」「Plus を見る」）と同じにしている。英語版は、アラートの訳がアプリで決まる前に書いたので、アラートの題とボタンの名前は書いていない（「Add Oshi」は今ある訳）。
1.3.0 からの「今ある無料の機能は今後も無料のままで、有料に移しません」は、推しの登録に上限を付けたので、無料のままの機能を名前で挙げる文に直した（掲載文と同じ）。

```
本アプリは、推しのライブ・誕生日・発売日などの予定を登録し、その日まであと何日かを数えるカウントダウンアプリです。

・アカウントの登録・ログインはありません（デモ用アカウントは不要です）。
・インターネットを通じた通信は行いません（購入のときに iOS が App Store と通信するだけです）。データはすべて端末の中に保存します。
・広告はありません。有料の機能「推し活カウントダウン Plus」があります（下記）。
・通知は、登録した予定の前（30 日前・7 日前・前日・当日・開始の 1 時間前）に端末の中で予約するローカル通知だけです。許可は最初の予定を保存したときに求めます。設定タブの「通知」で切り替えられます。

【確認の手順】
1. 初めて起動すると、推しの登録（ステップ 1 / 2）と最初の予定の登録（ステップ 2 / 2）の画面が出ます。「あとで」で飛ばすこともできます。
2. ホームの「予定を追加」から予定を登録すると、ホームに「あと N 日」が表示されます。予定を押すと、秒単位のカウントダウンの画面が開きます。
3. 「推し」タブで推しの登録・編集・削除ができます。写真は iOS の写真の選択画面で選んだものだけを読み込みます（写真ライブラリへのアクセスの許可は求めません）。
   写真を選ぶと調整画面が開き、拡大・縮小・移動・回転で丸い枠に写す範囲を決めます。保存するのは切り抜いた画像だけで、端末の外には送りません。
   Plus が使えないときは、推しを 5 人まで登録できます。5 人を登録したあとに「推し」タブの右上の「推しを登録」（＋）を押すと、「無料で登録できる推しは 5 人までです」というアラートが出て、「Plus を見る」で課金画面が開きます。
   Plus が使えるとき（Sandbox のアカウントで購入・復元したあと）は、6 人目からも登録できます。前のバージョンで 6 人以上を登録していた推しは消さず、表示・編集・削除・並べ替えもこれまでどおりできます（止めるのは新しい登録だけです）。
4. ホーム画面のウィジェット（「カウントダウン」「推しカウント」）を追加できます。カウントダウンはウィジェットを編集して表示する予定を選びます。カウントダウンはロック画面（丸・長方形・1 行）にも置けます。
5. 通知を押すと、その予定のカウントダウンの画面が開きます。
6. 開始の時刻がある予定の当日は、開始の 3 時間前から 1 時間後まで、ロック画面と Dynamic Island のライブアクティビティで開始までの残り時間を表示します（端末の中だけで動き、プッシュ通知は使いません）。
7. 設定タブの「推し活カウントダウン Plus」の行を押すと、課金画面が開きます。サブスクリプション（年額・月額）と、その下に買い切りが並び、購入の復元・利用規約・プライバシーポリシーのリンクがあります。
8. 予定のカウントダウンの画面の右上の共有のボタンから、「あと N 日」を正方形のカードの画像にしてシェアできます。画像は端末の中で作り、共有シートで利用者が選んだ先にだけ渡します（アプリからは送信しません）。
   写真への追加の許可は、共有シートの「画像を保存」を選んだときにだけ iOS が求めます（写真ライブラリの読み取りの許可は求めません）。
9. 設定タブの「着せ替え」の行を押すと、Plus の着せ替えの画面が開きます（Plus でなくても開けます）。上に見本（ホーム・予定の詳細・シェアのカード。下の切り替えか横のスワイプで替えます）、下に設定のタブがあります。
   ・背景：写真を選び、暗幕の濃さとぼかしの強さを変えます。「共通」の写真のほかに、推しごとの写真も選べます（ホームでその推しに絞り込んだときと、その推しの予定の詳細で使います）。
   ・飾り：推しの丸い写真を地に並べます。濃さ・量・出す推しを選べます。
   ・飾り（形と並べ方）：飾りの形（丸・ハート・星・缶バッジ・チェキ）と並べ方（ならべる・ちらす）を選べます。
   ・カード：ホームの先頭のカードの見た目を、推し色・ガラス・推しの写真から選べます。
   ・アイコン：ホーム画面のアプリアイコンの色を、推し色の 12 色から選べます。Plus が使えるときに色を替えると、iOS が「"推し活カウント"のアイコンを変更しました」という知らせ（OK のボタンだけ）を出します。購入・復元の直後に選んだ色へ替えるときと、解約・期限切れで標準のアイコンに戻すときにも出ます。iOS がアイコンを替えるたびに出す表示で、アプリの不具合ではありません。
   見本のとなりの「全画面」を押すと、見本を画面いっぱいに出して試着できます。見本を長押ししている間は、着せ替える前の見た目と比べられます。
   Plus でなくても、選んだ写真や色は保存され、見本に映ります（試着）。Plus が使えるようになると、ホームと予定の詳細（アイコンはホーム画面）に効きます。

【推し活カウントダウン Plus（App 内課金）】
推しの写真ウィジェット、アプリの着せ替え（背景・飾りを推しの写真にする。1.4.0 から推しごとの背景・アプリアイコンの色なども）と、6 人目からの推しの登録（1.4.0 から）を解放する有料の機能です。商品は次の 3 つです。
・Plus（年額） jp.shilokuma.OshiCon.plus.yearly：自動更新のサブスクリプション（1 年）。1 週間の無料のお試しがあります。
・Plus（月額） jp.shilokuma.OshiCon.plus.monthly：自動更新のサブスクリプション（1 か月）。
・Plus（買い切り） jp.shilokuma.OshiCon.plus.lifetime：非消耗型。一度の購入で、今後追加する Plus の機能も含めてずっと使えます。
年額と月額は同じサブスクリプショングループ（OshiCon Plus）です。サブスクリプションが有効な間（請求の猶予期間を含む）か、買い切りを購入したときに Plus が使えます。解約・期限切れのあとは見た目を標準に戻し、選んだ写真と登録した推しは端末の中に残します（推しが 5 人以上なら、新しく登録するときだけ課金画面へ案内します）。
購入・復元は StoreKit だけで行い、購入の状態は端末の中で確かめます。自前のサーバー・解析は使いません。
利用規約は Apple の標準の使用許諾契約（EULA）です。サブスクリプション中に買い切りを購入する場合は、サブスクリプションが自動では止まらず自分で解約する必要があることを、購入の前と後にお知らせします。
推しは 5 人まで無料で登録できます。予定の登録・カウントダウン・ホーム画面とロック画面のウィジェット・通知・ライブアクティビティ・シェアは、今後も無料です。
サブスクリプションで使い続けていただけるよう、Plus の着せ替えのテーマや飾りを今後も定期的に追加していく予定です（1.4.0 では、推しごとの背景・アプリアイコンの色・試着の画面などを追加しました）。

iPhone と iPad の両方に対応しています。
```

### 英語版

審査員向けの英語のメモ。スクリプト（`upload-app-store-metadata.rb`）はこのファイルの**最初の**コードブロックを読むので、今は上の日本語版が登録される。英語版を登録するなら、この英語版を上に移す。
1.4.0 で手順の 9 を足すときに、4,000 文字を超えていた（4,271 文字）ので、言い回しを詰め、細かい説明（写真の調整画面の操作・ロック画面のウィジェットの形・商品の表示名）を省いた（日本語版には残している）。
1.4.0 で推しの人数の上限（#371）を足すときも 4,000 文字を超えた（4,045 文字）ので、通知の許可と手順の 9 のアイコンの知らせの文を詰めた（3,989 文字）。

```
This app lets fans add upcoming events for their "oshi" (a favorite idol, artist or character), such as concerts and birthdays, and counts down the days to each.

- No account or sign-in (no demo account needed). No ads.
- No internet communication (only iOS talks to the App Store for purchases). All data stays on the device.
- Notifications are local only, scheduled before each event (30, 7 and 1 day before, on the day, 1 hour before the start). Permission is asked when the first event is saved; turn them off under "Notifications" in the Settings tab.

[How to review]
1. On first launch, add an oshi (Step 1 of 2) and a first event (Step 2 of 2), or skip both.
2. Add an event with "Add Event" on Home to see "N days left". Tap it for a countdown to the second.
3. The Oshi tab adds, edits and deletes oshi. Photos come only from the iOS photo picker (no photo library permission); only the cropped image is saved, on the device.
   Without Plus, up to 5 oshi: with 5, "Add Oshi" (+, top right) shows an alert leading to the purchase screen. With Plus (e.g. Sandbox), a 6th can be added. Existing oshi are kept.
4. Home Screen widgets "Countdown" and "Oshi Count" (edit Countdown to choose its event). Countdown also works on the Lock Screen.
5. Tapping a notification opens that event's countdown.
6. On the day of an event with a start time, a Live Activity (Lock Screen and Dynamic Island) shows the time left from 3 hours before to 1 hour after the start, on the device without push.
7. "Oshi Countdown Plus" in the Settings tab opens the purchase screen (subscriptions, one-time purchase, Restore Purchases, Terms of Use, Privacy Policy).
8. The share button on a countdown screen shares "N days left" as an image made on the device. iOS asks to add photos only if "Save Image" is chosen.
9. "Custom Look" in the Settings tab opens the Plus customization screen (also without Plus): previews of Home, Event Details and the share card at the top (switch below or swipe), setting tabs below.
   - Background: a photo with dimming and blur. Besides "Default", a photo per oshi (used when Home is filtered by that oshi and on its event details).
   - Decorations: round oshi photos on the background (opacity, amount, which oshi).
   - Decorations (shapes and layouts): circle, heart, star, can badge or instant photo; grid or scattered.
   - Card: the top card on Home in member color, glass or oshi photo.
   - Icon: the app icon in one of 12 member colors. With Plus, iOS shows its own alert ("You have changed the icon for "Oshi Countdown"", OK only) whenever the icon changes (also after a purchase or restore, and when a subscription ends). This is expected iOS behavior, not a bug.
   "Full Screen" shows the preview full screen; touch and hold to compare with before.
   Without Plus, choices are saved and shown in the previews (try-on). With Plus, they apply to Home and event details (the icon to the Home Screen).

[Oshi Countdown Plus (in-app purchases)]
Plus unlocks the Oshi Photo widget, Custom Look and a 6th oshi or more. Products:
- jp.shilokuma.OshiCon.plus.yearly: auto-renewable, 1 year, one-week free trial.
- jp.shilokuma.OshiCon.plus.monthly: auto-renewable, 1 month.
- jp.shilokuma.OshiCon.plus.lifetime: non-consumable; includes Plus features added later.
Yearly and monthly share one group (OshiCon Plus). Plus is available while a subscription is active (including billing grace period) or after the one-time purchase. After a subscription ends, the standard look returns; chosen photos and oshi stay on the device.
StoreKit only, checked on the device; no server of our own, no analytics. Terms of Use: Apple's standard EULA. A subscriber buying the one-time purchase is told before and after that the subscription does not stop automatically.
Events, countdowns, widgets, notifications, Live Activities and sharing stay free.
We add Plus options regularly (1.4.0: per-oshi backgrounds, icon colors, try-on screen).

The app supports iPhone and iPad.
```

## 審査で聞かれそうなこと

- **ユーザーが作る内容**: 推しの名前・写真・予定は本人の端末の中だけで、ほかの利用者に見せる機能は無い（通報・ブロックの仕組みは不要）
- **サブスクリプションの続く価値（ガイドライン 3.1.2(a)）**: Plus の着せ替えのテーマや飾りを定期的に足していく（メモに書いた予定を守る）。無料のままの機能（数える・ウィジェット・通知・ライブアクティビティ・ロック画面）は Plus に移さない。推しの登録は、1.4.0 から 5 人まで無料（6 人目からは Plus。#371）
- **メモの文字数**: App Store Connect のメモは 4,000 文字まで（`upload-app-store-metadata.rb` の `LIMITS`）。英語版は 4,000 文字に近いので、書き足すときは数える
- **アイコンの色を替えたときの知らせ**: `setAlternateIconName` でアイコンを替えると、iOS が毎回「アイコンを変更しました」の表示を出す（アプリからは消せない）。Plus のときに色を選んだとき・購入や復元の直後・解約や期限切れで戻すときに出る。手順の 9 に書いた
- **他社の商標・人物**: アプリの中に実在のアーティスト名や画像は入れていない。見本のデータやスクリーンショット（タスク 21）でも、実在の人物・作品名・ロゴを使わない

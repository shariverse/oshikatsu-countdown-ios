# 審査用メモ（下書き）

App Store Connect の「App Review に関する情報」→「メモ」に貼る。デモ用のアカウントは不要（ログインが無い）。

推し活カウントダウン Plus（App 内課金）の段落と確認の手順の 7 は、Plus の入口を App Store 版で出すバージョン（1.3.0）を、課金の商品と一緒に審査に出すときのもの。
それより前のバージョン（App Store 版では課金画面の入口を出さない）を審査に出すときは、この 2 か所を外し、「課金・広告はありません。」に戻して登録する。
3 つの商品の productId・期間・お試しは [in-app-purchases.json](in-app-purchases.json) と同じにする。

確認の手順の 9（着せ替えの画面）は 1.4.0 で足した。飾り（形と並べ方）とカードの選択肢の名前は、アプリの画面と同じ語にしている（英語版は Grid・Scatter など）。
アイコンの色を替えると iOS が必ず知らせ（OK だけの表示）を出すので、審査で不具合と取られないよう手順に書いた。

1.5.0 で、手順の 9 を作り直した着せ替えの画面（上の着せ替える推し・見本を押すとタブが開く・タブの並び。#387・#394）に合わせ、手順の 10（ステッカー。#374・#384〜#386・#397）を足した。
ステッカーの切り抜きは Vision の端末の中の推論で、写真もステッカーも外に送らないこと、被写体が見つからないときの表示（不具合と取られないよう）を書いた（[docs/sticker.md](../sticker.md)）。
推しのラベル（無料。#378・#383）は手順の 3 に 1 文で足した。ボタン・タブの名前はアプリの画面と同じ語にしている（英語版は Stickers・Make・Touch Up・Finish・Save and Place など）。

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
   推しにはグループ名などのラベルを付けられ、推しの一覧の「順位」「ラベル」の切り替えとホームの絞り込みで、ラベルごとにまとめて見られます（無料）。
4. ホーム画面のウィジェット（「カウントダウン」「推しカウント」）を追加できます。カウントダウンはウィジェットを編集して表示する予定を選びます。カウントダウンはロック画面（丸・長方形・1 行）にも置けます。
5. 通知を押すと、その予定のカウントダウンの画面が開きます。
6. 開始の時刻がある予定の当日は、開始の 3 時間前から 1 時間後まで、ロック画面と Dynamic Island のライブアクティビティで開始までの残り時間を表示します（端末の中だけで動き、プッシュ通知は使いません）。
7. 設定タブの「推し活カウントダウン Plus」の行を押すと、課金画面が開きます。サブスクリプション（年額・月額）と、その下に買い切りが並び、購入の復元・利用規約・プライバシーポリシーのリンクがあります。
8. 予定のカウントダウンの画面の右上の共有のボタンから、「あと N 日」を正方形のカードの画像にしてシェアできます。画像は端末の中で作り、共有シートで利用者が選んだ先にだけ渡します（アプリからは送信しません）。
   写真への追加の許可は、共有シートの「画像を保存」を選んだときにだけ iOS が求めます（写真ライブラリの読み取りの許可は求めません）。
9. 設定タブの「着せ替え」の行を押すと、Plus の着せ替えの画面が開きます（Plus でなくても開けます）。上から、着せ替える推し（「すべて」か推しごと）、見本（ホーム・予定の詳細・シェアのカード。下の切り替えか横のスワイプで替えます）、設定のタブ（背景・ステッカー・飾り・カード・アイコン）が並びます。見本の変えたい所を押しても、そのタブが開きます。
   ・背景：写真を選び、暗幕の濃さとぼかしの強さを変えます。上で「すべて」を選ぶと共通の写真を、推しを選ぶとその推しの写真（ホームでその推しに絞り込んだときと、その推しの予定の詳細で使います）を選べます。
   ・ステッカー：下の 10 をご覧ください。
   ・飾り：推しの写真を地に並べます。形（丸・ハート・星・缶バッジ・チェキ）・並べ方（ならべる・ちらす）・濃さ・量・出す推しを選べます。
   ・カード：ホームの先頭のカードの見た目を、推し色・ガラス・推しの写真から選べます。
   ・アイコン：ホーム画面のアプリアイコンの色を、推し色の 12 色から選べます。Plus が使えるときに色を替えると、iOS が「"推し活カウント"のアイコンを変更しました」という知らせ（OK のボタンだけ）を出します。購入・復元の直後に選んだ色へ替えるときと、解約・期限切れで標準のアイコンに戻すときにも出ます。iOS がアイコンを替えるたびに出す表示で、アプリの不具合ではありません。
   見本のとなりの「全画面」を押すと、見本を画面いっぱいに出して試着できます。見本を長押ししている間は、着せ替える前の見た目と比べられます。
   Plus でなくても、選んだ写真や色は保存され、見本に映ります（試着）。Plus が使えるようになると、ホームと予定の詳細（アイコンはホーム画面）に効きます。
10. ステッカー（1.5.0 で追加）：着せ替えの画面の「ステッカー」のタブの棚に、初めから 4 枚（クマのぬい・ウサギのぬい・ペンライト・うちわ）が入っています。
   ・作る：棚の「作る」を押し、iOS の写真の選択画面でぬいやグッズの写真を選ぶと、自動で被写体を切り抜きます（被写体が複数なら、押して選びます）。「手直し」で消す・戻すのブラシで形を直し、「仕上げ」で白いふちと影を選んで「保存して置く」を押します。
   ・置く：棚のステッカーを押すと、置く画面が開きます。ドラッグで動かし、2 本指で大きさと傾きを変えて「完了」を押すと、ホームと予定の詳細の地に映ります。上の切り替えで、画面（ホーム・予定の詳細）と推し（すべて・推しごと）を替えられます。
   ・切り抜きは iOS の Vision（端末の中の画像認識）で行い、写真も作ったステッカーも端末の外には送りません（通信はしません）。写真ライブラリへのアクセスの許可は求めず、選んだ写真だけを読み込みます。
   ・被写体が見つからない写真では「切り抜けませんでした」と出て、写真を選び直すか、ブラシで塗って作れます。
   ・Plus でなくても作って置けますが、映るのは見本と全画面の試着だけです（置く画面に「試着中」と出ます）。Plus が使えるようになると、ホームと予定の詳細に映ります。

【推し活カウントダウン Plus（App 内課金）】
推しの写真ウィジェットと、アプリの着せ替え（背景・飾りを推しの写真にする。1.4.0 から推しごとの背景・アプリアイコンの色なども、1.5.0 からステッカーも）を解放する有料の機能です。商品は次の 3 つです。
・Plus（年額） jp.shilokuma.OshiCon.plus.yearly：自動更新のサブスクリプション（1 年）。1 週間の無料のお試しがあります。
・Plus（月額） jp.shilokuma.OshiCon.plus.monthly：自動更新のサブスクリプション（1 か月）。
・Plus（買い切り） jp.shilokuma.OshiCon.plus.lifetime：非消耗型。一度の購入で、今後追加する Plus の機能も含めてずっと使えます。
年額と月額は同じサブスクリプショングループ（OshiCon Plus）です。サブスクリプションが有効な間（請求の猶予期間を含む）か、買い切りを購入したときに Plus が使えます。解約・期限切れのあとは見た目を標準に戻し、選んだ写真と作ったステッカーは端末の中に残します。
購入・復元は StoreKit だけで行い、購入の状態は端末の中で確かめます。自前のサーバー・解析は使いません。
利用規約は Apple の標準の使用許諾契約（EULA）です。サブスクリプション中に買い切りを購入する場合は、サブスクリプションが自動では止まらず自分で解約する必要があることを、購入の前と後にお知らせします。
今ある無料の機能（推しと予定の登録・推しのラベル・カウントダウン・ホーム画面とロック画面のウィジェット・通知・ライブアクティビティ）は今後も無料のままで、有料に移しません。
サブスクリプションで使い続けていただけるよう、Plus の着せ替えのテーマや飾りを今後も定期的に追加していく予定です（1.4.0 では推しごとの背景・アプリアイコンの色・試着の画面などを、1.5.0 では写真から作るステッカーと、初めから入っている 4 枚のステッカーを追加しました）。

iPhone と iPad の両方に対応しています。
```

### 英語版

審査員向けの英語のメモ。スクリプト（`upload-app-store-metadata.rb`）はこのファイルの**最初の**コードブロックを読むので、今は上の日本語版が登録される。英語版を登録するなら、この英語版を上に移す。
1.4.0 で手順の 9 を足すときに、4,000 文字を超えていた（4,271 文字）ので、言い回しを詰め、細かい説明（写真の調整画面の操作・ロック画面のウィジェットの形・商品の表示名）を省いた（日本語版には残している）。
1.5.0 で手順の 10（ステッカー）を足すと 4,834 文字になったので、もう一度詰めて 3,958 文字にした。省いたのは、推しの写真が切り抜いた画像だけ保存されること・通知の切り替えの場所・同梱のステッカーの名前・ステッカーの「試着中」の表示（日本語版には残している）。
手順の番号は日本語版と同じにしている。

```
Fans add events for their "oshi" (a favorite idol, artist or character), like concerts and birthdays, and the app counts down the days.

- No account or sign-in (no demo account needed). No ads.
- No internet communication (only iOS talks to the App Store for purchases). All data stays on the device.
- Local notifications only (30, 7 and 1 day before, on the day, 1 hour before), asked for when the first event is saved.

[How to review]
1. On first launch, add an oshi and an event (2 steps), or skip both.
2. "Add Event" on Home; tap an event for a countdown to the second.
3. The Oshi tab manages oshi. Photos come only from the iOS photo picker (no library permission). Free labels (e.g. group names) group oshi (Rank / Label) and filter Home.
4. Widgets "Countdown" (edit to choose the event; also on the Lock Screen) and "Oshi Count".
5. Tapping a notification opens that event's countdown.
6. On the day of an event with a start time, a Live Activity (Lock Screen, Dynamic Island) counts down from 3 h before to 1 h after the start, without push.
7. "Oshi Countdown Plus" in Settings opens the purchase screen (subscriptions, one-time purchase, Restore Purchases, Terms of Use, Privacy Policy).
8. Sharing from a countdown makes an "N days left" image on the device; iOS asks to add photos only on "Save Image".
9. "Custom Look" in Settings (also without Plus): the oshi to customize ("All" or one) on top, then previews (Home, Event Details, share card; switch or swipe) and tabs (Background, Stickers, Decorations, Card, Icon). Tapping a part of a preview opens its tab.
   - Background: photo, dimming, blur. "All" sets the default photo; an oshi, one for Home filtered by it and its events.
   - Decorations: oshi photos on the background (shape, layout, opacity, amount, oshi).
   - Card: the top card on Home in member color, glass or oshi photo.
   - Icon: 12 member colors. With Plus, iOS shows its own alert ("You have changed the icon for "Oshi Countdown"", OK only) on every change, also after purchase/restore and when a subscription ends. Expected iOS behavior, not a bug.
   "Full Screen" tries it on full screen; touch and hold to compare with before.
   Without Plus, choices show only in the previews (try-on); with Plus, on Home and event details (the icon on the Home Screen).
10. Stickers (new in 1.5.0), in the Stickers tab (4 included):
   - Tap "Make" and choose a photo (e.g. of a plushie); the subject is cut out automatically (tap to pick if several). "Touch Up" (brushes), "Finish" (white border, shadow), "Save and Place".
   - Tap a sticker to place it (drag; two fingers to resize and rotate), then "Done". It shows on Home and event details; the top menu switches screen and oshi.
   - Cutting out runs on the device (Apple's Vision framework); photos and stickers never leave it. If no subject is found, the app offers another photo or the brush.
   - Without Plus, stickers show only in the previews.

[Oshi Countdown Plus (in-app purchases)]
Plus unlocks the Oshi Photo widget and Custom Look. Products:
- jp.shilokuma.OshiCon.plus.yearly: auto-renewable, 1 year, one-week free trial.
- jp.shilokuma.OshiCon.plus.monthly: auto-renewable, 1 month.
- jp.shilokuma.OshiCon.plus.lifetime: non-consumable; includes Plus features added later.
Yearly and monthly share one group (OshiCon Plus). Plus works while a subscription is active (incl. billing grace period) or after the one-time purchase. When it ends, the standard look returns; photos and stickers stay.
StoreKit only, checked on the device; no own server, no analytics. Terms of Use: Apple's standard EULA. Subscribers buying the one-time purchase are told before and after that the subscription won't stop by itself.
All existing free features (events, labels, countdowns, widgets, notifications, Live Activities, sharing) stay free.
We add Plus options regularly (1.4.0: per-oshi backgrounds, icon colors; 1.5.0: stickers).

The app supports iPhone and iPad.
```

## 審査で聞かれそうなこと

- **ユーザーが作る内容**: 推しの名前・写真・予定は本人の端末の中だけで、ほかの利用者に見せる機能は無い（通報・ブロックの仕組みは不要）
- **サブスクリプションの続く価値（ガイドライン 3.1.2(a)）**: Plus の着せ替えのテーマや飾りを定期的に足していく（メモに書いた予定を守る）。今ある無料の機能（数える・ウィジェット・通知・ライブアクティビティ・ロック画面）は Plus に移さない
- **メモの文字数**: App Store Connect のメモは 4,000 文字まで（`upload-app-store-metadata.rb` の `LIMITS`。Ruby の `String#length` で数える）。1.5.0 で日本語版は約 3,500 文字、英語版は 3,958 文字。英語版は 4,000 文字に近いので、書き足すときは数える
- **ステッカーの切り抜き**: Vision（`VNGenerateForegroundInstanceMaskRequest`）の端末の中の推論で、写真も作ったステッカーも端末の外に送らない。写真は `PhotosPicker` で選んだものだけを読み、写真ライブラリの許可は求めない（[docs/sticker.md](../sticker.md)）。
  初めから入っている 4 枚（クマのぬい・ウサギのぬい・ペンライト・うちわ）は、1.5.0 のデザインで描いた絵で、実在のキャラクター・商品ではない。手順の 10 に書いた
- **アイコンの色を替えたときの知らせ**: `setAlternateIconName` でアイコンを替えると、iOS が毎回「アイコンを変更しました」の表示を出す（アプリからは消せない）。Plus のときに色を選んだとき・購入や復元の直後・解約や期限切れで戻すときに出る。手順の 9 に書いた
- **他社の商標・人物**: アプリの中に実在のアーティスト名や画像は入れていない。見本のデータやスクリーンショット（タスク 21）でも、実在の人物・作品名・ロゴを使わない

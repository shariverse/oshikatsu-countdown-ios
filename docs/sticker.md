# ステッカーの切り抜きと置き方（画面より下の層）

1.5.0 で Plus の着せ替えに足す「ステッカーの背景」（2026-12-01 のオーナーの決定）の、写真から被写体を切り抜く仕組みと、作ったステッカーの棚・置き方・地に描く層。
ぬいなどの写真から被写体を Apple の端末の中の画像認識（Vision）で切り抜き、消す・戻すのブラシで手直しして、透過の PNG のステッカーにする。
作ったステッカーは棚に入れ、ホームと予定の詳細の地に置く。依頼は Issue #374（切り抜き）と #384（棚・置き方・地の層）。

> 作る画面（#385）・置く画面（#386）は、着せ替えの画面の「ステッカー」のタブ（#394）から開く。
> デザインは 1.5.0 のデザインのキャンバスの B2（タブ）・C（作る）・D（置く）で、2026-12-01 に付箋の案のまま承認された。

## 流れ

1. **読む・探す**: `StickerCutout.prepare(data:detector:maxWorkingPixelLength:)`（メインアクターの外）
   - 写真のデータ（HEIC・JPEG・PNG など）を ImageIO のサムネイルで、EXIF の向きを画素に反映し、長い辺 **2048px**（`StickerCutout.maxWorkingPixelLength`）以下に縮めて読む（拡大はしない）。
     これを「作業用の画像」と呼び、マスク・筆跡・書き出しの座標はすべてこの画像の画素で数える
   - 被写体を探す（`StickerSubjectDetecting`）。結果は `StickerDetectionResult`: 見つかった（`.found(StickerSubjects)`）・見つからない（`.noSubject`）・探せない（`.failed(StickerDetectionFailure)`）
   - 写真を読めなければ nil
2. **選ぶ・手直しする**: `StickerSource.makeEditor()` の `StickerMaskEditor`
   - 被写体が見つかれば、はじめはすべての被写体を選ぶ。見つからない・探せないときは、すべて透明から始めて戻すのブラシで塗れる
3. **書き出す**: `StickerRenderer.export(image:mask:options:)`（メインアクターの外）で透過の PNG（`StickerExport`）
4. **保存する**: `StickerLibrary.save(pngData:)`（`AppearanceStore.stickers`）。消すのは `delete(fileName:)`

どれも端末の中だけで行い、通信しない。Vision も端末の中の推論で、写真を外に送らない。

## コードの場所

| 役割 | 場所 |
| --- | --- |
| 入口（読む・探す）と、作業用の画像と結果（`StickerSource`） | `OshiCon/Sticker/StickerCutout.swift` |
| 被写体を探す差し替え口（`StickerSubjectDetecting`）・Vision・どちらを使うか（`StickerSubjectDetection.forLaunch`） | `OshiCon/Sticker/StickerSubjectDetector.swift` |
| 決まった結果を返す偽物（テスト・UI テスト・Simulator） | `OshiCon/Sticker/FixedStickerSubjectDetector.swift` |
| 見つかった被写体・選び方・結果の型 | `OshiCon/Sticker/StickerSubjects.swift` |
| マスク（画素ごとの不透明度）と Vision のマスクの読み込み | `OshiCon/Sticker/StickerMask.swift` |
| ブラシの筆跡と、筆跡が画素を覆う割合・マスクへの重ね方 | `OshiCon/Sticker/StickerBrush.swift` |
| 手直し（選び直し・筆跡・元に戻す・やり直し） | `OshiCon/Sticker/StickerMaskEditor.swift` |
| 書き出す範囲と大きさ・決まり（`StickerExportOptions`・`StickerOutline`） | `OshiCon/Sticker/StickerExportLayout.swift` |
| 書き出し（切り抜き・白いふち・PNG） | `OshiCon/Sticker/StickerRenderer.swift` |
| 白いふち（距離変換） | `OshiCon/Sticker/StickerOutlineMask.swift` |
| 保存 | `OshiCon/Sticker/StickerLibrary.swift`（置き場所は `AppGroupContainer.stickersDirectory`） |

## 決まり

### 座標

- 作業用の画像の画素。原点は左上、x は右、y は下。画素 (x, y) は [x, x + 1) × [y, y + 1) を受け持つ（中心は (x + 0.5, y + 0.5)）
- 画面の点から作業用の画像の画素に直すのは画面の側（タップした点・筆の通った点・筆の太さ）。拡大して描いているときは、筆の太さを画面の倍率で割って渡す
- 画像の外の点・とても大きい値・NaN を渡しても落ちない（画像の中だけを扱う。タップの許す幅は画像の長い辺まで）

### 被写体を探す（Vision）

- `VNGenerateForegroundInstanceMaskRequest`（iOS 17 から）。向きを反映した画像を `.up` で渡す
- 被写体（インスタンス）ごとに、作業用の画像と同じ大きさのなめらかなマスク（`generateScaledMaskForImage`。32 bit の浮動小数点 0〜1）を作り、0〜255 にして持つ（`StickerMask(pixelBuffer:)`）
- 不透明な画素の無いマスクは被写体に数えない。1 つも残らなければ「見つからない」
- 取り消された（`Task.isCancelled`）ら `.failed(.cancelled)`、Vision のエラーは `.failed(.vision(code:))`、マスクが読めない・大きさが合わなければ `.failed(.unexpectedMask)`

### 被写体を選ぶ

- `StickerSubjectSelection`: すべて（`.all`）か、番号（`StickerSubjects.masks` の添字）で選ぶ（`.subjects`）。選んだ被写体のマスクを画素ごとの最大で合わせる
- タップした点の被写体は `StickerSubjects.subject(at:tolerance:)`: その画素で不透明度が半分（128）以上の被写体のうちいちばん不透明なもの。
  無ければ `tolerance`（画素）以内でいちばん近い被写体（指の太さのぶんずれても選べるように）
- 選ぶ・外すは `StickerSubjectSelection.toggling(_:count:)`（すべてを選んだら `.all`）

### 手直し（`StickerMaskEditor`）

- 今のマスク = 選んだ被写体を合わせたマスクに、筆跡を描いた順に重ねたもの
- ブラシ（`StickerBrushStroke`）: 消す（`erase`）・戻す（`restore`）、筆の通った点、太さ（直径。1 画素以上）、ふちのぼかし（0〜1）
  - 筆跡が画素を覆う割合（`StickerStrokeCoverage`）は、画素の中心から筆の通った線分までの距離で決める。半径の内側の「ぼかしの幅」（半径 × ぼかし。1 画素以上）で 255 から 0 へなめらか（smoothstep）に下げる
  - 続く 2 点の間は線分で結ぶ（点が離れていてもすき間を空けない）。同じ筆跡の中で重なったところは濃くならない（線分ごとに大きいほうを残す）
  - 消すは a × (1 − c)、戻すは a + (1 − a) × c（a は不透明度、c は覆う割合）
- 描いている途中は、`StickerStrokeCoverage.addSegment(from:to:of:)` で線分を足していき、`previewMask(with:mode:)` で今のマスクに重ねて見せる（今のマスクは変えない）。
  指を離したら `apply(_:)` で筆跡として重ねる（線分を足していったものと、まるごと重ねたものは同じになる）
- 被写体を選び直しても筆跡は残し、下のマスクだけを替える。`clearStrokes()` で筆跡をすべて消して自動の切り抜きに戻す
- 元に戻す・やり直しは、筆跡・選び直し・筆跡をすべて消す、の 1 手ずつ。新しく手を足すと、やり直せる手は消える
- 元に戻すときは、筆跡 8 本（`checkpointInterval`）ごとに控えた途中の結果から描き直す。控えは新しいほうから 4 個（`maximumCheckpoints`）まで
  （作業用の画像が 2048 × 1536 なら 1 個 約 3MB）。控えより前まで戻るときは最初から描き直し、その途中で控えを取り直す

### 書き出す（`StickerRenderer`）

- 被写体の範囲: 不透明度が 8（約 3%。`boundsThreshold`）以上の画素を囲む最小の範囲。Vision のマスクのごく薄いにじみで範囲が広がらないようにする。そのような画素が無ければ書き出さない
- 余白: 範囲の長い辺 × 4%（`paddingRatio`）。白いふちを付けるときは、ふちの太さのぶんも足す（ふちの太さ + 1 画素以上）。写真の外にはみ出してよい（はみ出したところは透明か白いふち）。
  余白とふちの割合は 0〜1 に収める（負の値・NaN は 0）
- 大きさ: 長い辺 **1024px**（`StickerExportOptions.defaultMaxPixelLength`）まで縦横比のまま縮める。小さい被写体は拡大しない
- 白いふち（`StickerOutline`。nil なら付けない）: 太さは範囲の長い辺 × 3%（`StickerOutline.standard`。割合は変えられる）。
  被写体（不透明度 128 以上）からの距離（ユークリッド距離変換）が太さの内側を白く不透明にし、外の 1 画素でなめらかに透明にする。写真はふちの上に重ねる。
  手直しで被写体の中に穴を空けたときは、穴の内側にもふちが付く。使うかどうか・太さはデザインで決める
- 色空間は写真のもの（HDR・extended range は Display P3 に落とす。`PhotoResizer.outputColorSpaces(for:)`）。8 bit の乗算済みアルファで描き、PNG にする。位置情報などのメタデータは付けない

### 保存（`StickerLibrary`）

- App Group のコンテナの `Library/Application Support/Stickers`（推しの写真と背景の写真の `Photos` の隣）に `<UUID>.png` で置く。ファイルの保護は推しの写真と同じ（初回のロックの解除まで）
- ファイル名は `<UUID>.png` だけを扱い、ほかの名前（ディレクトリの外を指すものなど）は読まない・消さない
- メモリ上のストア（UI テスト・スクリーンショット）では、背景の写真の一時ディレクトリの中の `Stickers` に置き、起動のたびに空にする（`AppearanceStore.volatile`）
- 棚と、どこに何枚・どの設定で置くかは、着せ替えの設定（`AppearanceSettings`。UserDefaults）に持つ（下の「棚と置き方」）。SwiftData のスキーマは変えない。
  棚から消すときは、ファイルも消す（`AppearanceStore.deleteSticker(fileName:)`）
- 棚に保存するステッカーは、白いふちを付けずに書き出す（`StickerExportOptions.shelf`）。ふちは置いた 1 枚ずつ ON/OFF できるので、描くときに付ける（下の「地に描く」）。
  書き出すときは、ふちを付けたときと同じ余白を空けておく（`outlineSpace`）ので、ふちの ON/OFF でステッカーの大きさは変わらない

## 棚と置き方（`OshiCon/Appearance/StickerPlacement.swift`・`AppearanceSettings`）

- **棚**（`ShelfSticker`。`AppearanceSettings.stickerShelf`）: 作ったステッカー。新しいものが先。**50 枚まで**（`StickerPlacementRules.maxShelfCount`）。
  1 枚ごとに、置くときの白いふち・影の既定（仕上げで選ぶ。既定はどちらも ON）を持つ
- **置き方**（`PlacedSticker`。`AppearanceSettings.stickerPlacements`）: 行き先（`StickerPlacementTarget`）ごとに、置いたステッカーの並び（後ろほど手前）
  - 行き先は、画面（`StickerScreen`。ホーム・予定の詳細）× 共通・推しごと（`StickerScope`）。**1 つの行き先に 10 枚まで**（`maxStickersPerTarget`）
  - 推しの画面（ホームの絞り込み・その推しの予定の詳細）では、**その推しの置き方があればそれだけ、無ければ共通の置き方**（`stickers(on:oshiID:)`。背景の写真と同じ。共通と足し合わせない）。
    推しの置き方を空にすると、行き先ごと外し、共通の置き方に戻る
  - 位置は、背景の写真と同じ縦長の枠（約 9:19.5。`PhotoCrop.backgroundAspectRatio`）に対する割合。中心（`centerX`・`centerY`。0〜1）、
    大きさ（`size`。ステッカーの長い辺の、枠の幅に対する割合。**10%〜100%**。足したときは 40%）、傾き（`rotation`。度。-180 以上 180 未満）、白いふち・影
  - 足すときは、真ん中（予定の詳細は下のほう、縦 80%）から、置いている枚数ぶん右下へ 4% ずつずらす（5 枚ごとに戻す。`newCenter(on:existingCount:)`）
- 棚から消すと、置いたものもすべての行き先から外す（`removeShelfSticker(fileName:)`）。推しを削除すると、その推しの置き方をすべての画面から外す（`OshiEditing.delete(oshiID:)` → `AppearanceStore.removeStickerPlacements(for:)`）
- UserDefaults には JSON で書く（`StickerSettingsCoding`。キーは `AppStorageKey.appearanceStickerShelf`・`appearanceStickerPlacements`）。
  読むときは、壊れた項目だけを飛ばし、置き場所の外を指す名前・棚に無いステッカー・上限を超えた分を使わず、値を範囲に収める
- Plus でなくても作って置いて残せる。ホームと予定の詳細に映すのは Plus のときだけ（`AppearanceRendering`）。見本と全画面の試着には Plus でなくても映す（`AppearancePreview.rendering`）

## 同梱のステッカー（`OshiCon/Sticker/BundledSticker.swift`。#397）

1.5.0 のデザインのキャンバスで描いた 4 つの絵（クマのぬい・ウサギのぬい・ペンライト・うちわ）を、アプリに同梱する。
写真から作らなくても、着せ替えの「ステッカー」のタブの棚に初めから並び、すぐに置いて試せる（2026-12-02 のオーナーの決定）。

- 絵の元は `docs/design/stickers/*.svg`（キャンバスの SVG のまま）。同梱する透過の PNG は `OshiCon/Sticker/Bundled/BundledSticker-<名前>.png`。
  絵を直したり足したりしたら `scripts/make-bundled-stickers.py`（Google Chrome のヘッドレスで描く）で書き出し直す。
  PNG は、絵の長い辺を 1000px にし、まわりに透明の余白を付けただけのもの（SVG の枠から少しはみ出すうちわの縁の玉も切らない）
- 棚に入れるときに、作ったステッカーと同じ形（`StickerExportOptions.shelf`。被写体の周りの余白・白いふちのぶんの余白・長い辺 1024px）に描き直す
  （`StickerRenderer.shelfImage(fromTransparent:)`）。不透明度は絵のものをそのまま使い、マスクと掛け合わせない（なめらかな端が細らない）。
  白いふちは作ったステッカーと同じく保存せず、描くときに付ける
- 入れるのは起動したとき（`OshiCon` の init → `AppearanceStore.addBundledStickers(_:bundle:)`）。白いふち・影は ON で、棚にクマ・ウサギ・ペンライト・うちわの順に並ぶ
  - 入れた絵は覚え（`AppearanceSettings.addedBundledStickerIDs`。キーは `AppStorageKey.appearanceBundledStickers`）、**棚から消しても入れ直さない**
  - あとの版で絵を足したら（`BundledSticker.all` の末尾に足す）、更新した人の棚には、まだ入れていない絵だけを先頭に足す。`id` は一度配ったら変えない
  - 棚の 50 枚に数える。棚がいっぱいで入れられなかった絵も、入れたことにする（棚が空いたときに、急に増えないように）
  - 同梱の PNG が読めない絵は飛ばし、保存に失敗したらそこでやめる（どちらも入れたことにせず、次の起動でもう一度入れる）
- メモリ上のストア（UI テスト・スクリーンショット）では、今の UI テストの棚の枚数を変えないよう、`-bundledStickers` のときだけ入れる
- 読み上げは、作ったステッカーと同じ「ステッカー 1」など（名前は付けない）

## 地に描く（`StickerGroundLayer`）

- 描くものは `AppearanceRendering.stickers`（`init(settings:isPlusUnlocked:oshiID:screen:)`。画面を決めない `screen: nil`（シェアのカード）なら置かない）
- ホームの地（`AppearanceScreenBackground`）では、飾りの上・上の端の覆い（`AppearanceStatusBarFade`）の下に重ねる。地の上の View なので、カードの後ろに入り（文字の上に重ねない）、
  透かすカード（ガラス・透かした一覧のカード）では、地を描き直すのでステッカーも透けて見える
- 予定の詳細の地（`AppearanceDetailBackground`）では、上の写真が溶け始める所より下にだけ映す（飾りと同じマスク）。位置は画面全体の縦長の枠に対する割合
- ステッカーを置いているときは、背景の写真・飾りと同じく、地の上の文字に板を敷き、ホームの上の端を覆う（`drawsPhotosOnGround` に数える）
- 枠は `AppearanceBackgroundLayout.photoFrame`（縦向きの iPhone では地を覆う枠、iPad・横向きでは高さに合わせて中央に置いた枠）。iPad・横向きでは写真と一緒に中央に寄る
- 画像は `StickerImageCache` が、描く大きさに要る画素以上のいちばん小さい段（128・256・384・512・768・1024px）で読み、白いふちを付けたものも覚えておく
  （ホームの地・透かすカードの後ろ・見本で同じものを何度も読まない）。白いふちは `StickerRenderer.outlined(_:)` が、画像の中の被写体の範囲の長い辺 × 3% で付ける（書き出しで付けるふちと同じ）
- 影は `StickerShadowStyle`（ライトで不透明度 0.28、暗い地で見えにくいのでダークは 0.55。ぼかしは長い辺の 2.5%）
- 読み上げない・押せる範囲を変えない。UI テストの口（`home.appearance`・`eventDetail.appearance`）の値に、置いた枚数を `stickers:<枚数>` で足す。見本の読み上げの値には「ステッカー 3 枚」を足す

## 作る画面（`OshiCon/Screens/Sticker/`。#385）

デザインのキャンバスの C1〜C6。棚・置く画面の「作る」で OS の写真の選択画面（`PhotosPicker`。許可は要らない）を開き、選んだらすぐ全画面で開く（`stickerMaker(isPresented:onSaved:)`）。

| 役割 | 場所 |
| --- | --- |
| 手順と決まり（次の手順・ブラシの太さ・拡大・写真の置き方・画素への変換） | `OshiCon/Sticker/StickerMakerFlow.swift` |
| 画面の状態（読む・探す・選ぶ・手直し・書き出し・保存） | `StickerMakerModel.swift` |
| 画面（上の手順・バー・写真を選び直す） | `StickerMakerScreen.swift` |
| 切り抜く（探している間・被写体が複数・切り抜けなかった） | `StickerMakerPhases.swift` |
| 手直し（塗る面・虫めがね・道具） | `StickerEditingView.swift`（1 本指で塗る・2 本指で拡大と移動は `StickerTouchSurface.swift`） |
| 仕上げ（明るい地と暗い地・白いふち・影・保存） | `StickerFinishingView.swift` |
| 「作る」から写真を選んで開く | `StickerMakerLauncher.swift` |

- 手順は 3 つ（切り抜く → 手直し → 仕上げ）。被写体が 1 つなら手直しへ、複数なら選ぶ、見つからない・探せないなら切り抜けなかった（`StickerMakerFlow.phase(after:)`）
- 被写体を選ぶ: タップした点の被写体（少し外でも 12pt まで）を選ぶ・外す。「すべて選ぶ」。選んだものを 1 枚にする。読み上げでは被写体ごとのボタン（「被写体 1」）
- 切り抜けなかった・写真は読めた: 「ブラシで塗って作る」で、すべて透明から戻すのブラシで始める。写真が読めなければ、写真を選び直すだけ
- 手直し: ブラシの太さは画面で 8〜80pt（既定 24pt）で、今の拡大の画素 1 つの pt で割って画素にする。ぼかしは太さの 35%。
  拡大は 1〜8 倍で、写真の半分までは枠の外に動かせる。2 本指を触れたら、塗っている途中の筆跡は捨てる。戻すときは元の写真を不透明度 0.3 で見せる
- 仕上げ: 棚に保存するステッカー（`StickerExportOptions.shelf`。ふちなし）に書き出し、見本には白いふちを付けたもの（`StickerRenderer.outlined(_:)`）を出す。
  選んだ白いふち・影は、置くときの既定（`ShelfSticker.hasOutline`・`hasShadow`）。「保存して置く」で置く画面を開いて足す。棚が 50 枚なら保存できない
- 読み上げでは塗る面を使わないので、自動で切り抜いた形のまま「次へ」で仕上げに進む

## 置く画面（`OshiCon/Screens/Sticker/`。#386）

デザインのキャンバスの D1・D2。棚のステッカーを押すか「置き方を変える」で、全画面で開く（`StickerPlacementScreen`）。

| 役割 | 場所 |
| --- | --- |
| 編集している置き方（すべての行き先の下書き・元に戻す・やり直し・10 枚の上限） | `OshiCon/Appearance/StickerPlacementDraft.swift` |
| 画面（上のバー・札・棚の板・保存） | `StickerPlacementScreen.swift` |
| ステッカーを動かす面（ドラッグ・2 本指・角のつまみ・読み上げの操作） | `StickerPlacementCanvas.swift` |
| 後ろの地と薄く出す中身（ホーム・予定の詳細の部品で組む） | `StickerPlacementBackdrop.swift` |
| 棚の板（足す・枚数・白いふち・影・取り消す・やり直す）と、選んだステッカーの操作（前へ・後ろへ・複製・削除） | `StickerPlacementPanel.swift` |
| 行き先（画面 × すべて・推し）の切り替え | `StickerPlacementTargetMenu.swift` |
| 着せ替えの画面の「ステッカー」のタブの中身（置いた枚数・置き方を変える・棚・棚から削除） | `StickerShelfTab.swift` |

- 位置は地と同じ縦長の枠（`AppearanceBackgroundLayout.photoFrame`）に対する割合。画面いっぱいで描くので、ホームと予定の詳細の地と同じ所に置ける
- 上のバー（キャンセル・行き先・完了）・札・棚の板・短い案内は、安全領域の中に並べる（押せない透明の面の上下に重ねる）。
  地・薄く出す中身・斜線・動かす面・選んだステッカーの操作は、その後ろ（`background`）に `ignoresSafeArea()` で画面いっぱいに敷く。
  安全領域の幅は広げる前の面で測って渡す（広げた面の中では 0 になる）。バーと棚の位置を、画面いっぱいに広げる面の大きさの計算に頼らない（#400）
- 地はステッカーを除いた着せ替え（Plus でなくても試着と同じく描く。`AppearancePreview.rendering`）。中身は不透明度 0.4 で薄く出し、目の印で消せる
- ホームは上の端（`AppearanceBackgroundStyle.statusBarFadeHeight`）を斜線で示す。予定の詳細は上の写真が溶け始める所（`EventDetailHeaderLayout.fadeStart`）までを斜線で示し、
  ステッカーの中心をそこより下に収める。中身のカードの下端から画面の下までを点線で示す（地が見える所）
- 2 本指の操作は、選んでいるステッカーに効く。1 回のドラッグ・2 本指・角のつまみの操作は、まとめて 1 つの変更として元に戻す
- 「完了」で変えた行き先だけを保存する（`StickerPlacementDraft.changedPlacements`）。「キャンセル」では何も変えない
- 2 本指の操作の案内は、初めて足したときだけ出す（`AppStorageKey.stickerGestureHintShown`）
- 読み上げでは、ステッカーを 1 枚ずつボタンにし（「ステッカー 1」）、操作で前へ・後ろへ・複製・削除・大きく（1.15 倍）・小さく・回す（15 度）・動かす（枠の 5%）

## 差し替え口とテストの口

- 被写体を探すのは `StickerSubjectDetecting`（同期の関数。`StickerCutout.prepare` がメインアクターの外で呼ぶ）の後ろに置く
- どれを使うかは `StickerSubjectDetection.forLaunch()`:
  - 起動引数 `-useTestStickerCutout`（メモリ上のストアのときだけ。`LaunchOptions.testStickerCutoutOutcome`）: 偽物（`FixedStickerSubjectDetector`）。
    引数だけなら被写体が 2 つ（左寄りの大きい楕円と右寄りの小さい楕円）、続けて `noSubject` なら見つからない、`failure` なら探せない（Simulator の Vision と同じ `.vision(code: 9)`）
  - Simulator: 被写体が 2 つの偽物（下の「Simulator」）
  - 端末: Vision
- 写真を選ぶところは、推しの写真と同じく `-useTestPhoto` で `PhotosPicker` の代わりに生成した画像を選べるようにする（画面を作るとき）

- 着せ替えの画面につなぐ所（#394）: 「ステッカー」のタブ（`AppearanceEditorTab.sticker`。並びの 2 番目。推しごと）に `StickerShelfTab` を置き、推しの帯で選んだ推しを渡す。
  置く画面と作る画面は着せ替えの画面（`AppearanceSettingsScreen`）が全画面で開く。行き先は、映している見本の画面（予定の詳細ならその画面、ほかはホーム）× 推しの帯の推し。
  見本の中のステッカー（すべてを囲む範囲。`AppearancePreviewRegion.stickers`）を押しても、読み上げの見本の操作「ステッカーを置く」でも、置く画面を開く。
  「ステッカー」のタブでは、見本の中のステッカーを点線で囲む。シェアの見本では、ステッカーが映らないことの案内を出す
- 同梱のステッカー: `-bundledStickers`（メモリ上のストアのとき。端末のストアではいつも入れる）。クマ・ウサギ・ペンライト・うちわの 4 枚を棚に入れる（`BundledSticker`）
- 見本のステッカー: `-sampleStickers`（メモリ上のストアのとき）。色分けした画像から偽物の被写体を切り抜いた 3 枚を棚に入れる（`StickerSamples`）。続けて `placed` を渡すと、ホームと予定の詳細の共通の置き方にも置く
- UI テスト（どれも着せ替えの画面の「ステッカー」のタブから開く）: `StickerMakerUITests`（被写体が 2 つ → 選ぶ → 手直し → 仕上げ → 保存して置く・見つからないときにブラシで塗って作る・探せないときに選び直す・キャンセル）。
  「作る」は `-useTestPhoto` で、写真の選択画面の代わりに生成した画像ですぐ作る画面を開く
- UI テスト: `StickerPlacementUITests`（棚から足して置く・取り消す・やり直す・動かす・複製・削除・10 枚の上限・キャンセル・Plus でない人（見本と全画面の試着にだけ映る）・
  予定の詳細・推しの帯で選んだ推しの分・見本のステッカーを押して開く・棚から削除・同梱のステッカーが初めから棚にあり置ける）

### 単体テスト（`OshiConTests/Sticker/`）

| ファイル | 確かめること |
| --- | --- |
| `StickerMaskTests` | 範囲・合わせ方・グレースケールの画像・Vision のマスク（32 bit の浮動小数点と 8 bit。行の余り・範囲の外・NaN） |
| `StickerSubjectsTests` | 空のマスクを除く・選び方・タップした点の被写体（許す幅・重なり・半分より薄いところ）・選ぶ／外す |
| `StickerBrushTests` | 丸・ぼかし・線分のすき間・少しずつ足す＝まるごと・重なっても濃くならない・画像の外・太さとぼかしの範囲・消す／戻すの式 |
| `StickerMaskEditorTests` | 消す・戻す・順番・元に戻す・やり直し・選び直し・筆跡を消す・筆跡が多いときの元に戻す（控え）・途中の見せ方・被写体なし |
| `StickerExportLayoutTests` | 余白・ふち・縮め方・余白の下限・描く矩形 |
| `StickerRendererTests`（`StickerOutlineMaskTests` も） | 切り抜き・半透明・白いふち・写真の端・縮め方・書き出さないとき・PNG・距離変換 |
| `StickerCutoutTests` | 縮め方・拡大しない・向き（EXIF）・読めないデータ・被写体なし／失敗・大きさの合わないマスク・読んでから書き出すまで |
| `StickerSubjectDetectionTests` | 偽物の結果・どれを使うか・起動引数 |
| `StickerLibraryTests` | 保存・読み込み（透過のまま）・削除・ファイル名・置き場所・メモリ上のストア |
| `BundledStickerTests`（`BundledStickerStoreTests` も） | 同梱の絵の並びと id・同梱の PNG が棚の形にできるか・透過の画像の描き直し・起動引数・初めて入れる・2 回目と消した後・あとで足した絵・棚がいっぱい・読めない絵・保存の失敗 |

Vision そのものは Simulator で動かないため、単体テストでは確かめない（マスクの読み込み `StickerMask(pixelBuffer:)` は確かめる）。

## Simulator

**Vision の `VNGenerateForegroundInstanceMaskRequest` は Simulator で動かない。** 2026-12-01 に iOS 17.5・26.5・27.0 の Simulator（Xcode 26.6、Apple シリコンの Mac）で確かめた。

- どれも `perform` が `Error Domain=com.apple.Vision Code=9 "Could not create inference context"`（`VNErrorCode.internalError`）で失敗する
- 計算する装置（`supportedComputeStageDevices`）の候補が Simulator の GPU（`Apple iOS simulator GPU`）だけで、CPU を選べない
- 同じコードを macOS（Mac のコマンドラインのツール）で動かすと切り抜ける（下の「処理時間とメモリ」）

そのため、Simulator では `StickerSubjectDetection.forLaunch()` が偽物（被写体が 2 つの楕円）を使う。画面を作るときは、選ぶ・手直し・書き出しを Simulator で確かめ、Vision の切り抜きの質は実機で確かめる。

## 処理時間とメモリ（Mac で測った目安）

Apple シリコンの Mac（負荷の高い状態）で、最適化したビルドのコマンドラインのツールから測った。実機の値は「実機で確かめること」で測る。

| 処理 | 時間 |
| --- | --- |
| Vision の 1 回目（モデルの読み込みを含む） | 約 3.5 秒（1024px の画像） |
| Vision の 2 回目から（2048 × 819px・被写体 2 つ） | 約 55ms |
| 筆跡 1 本（120 点・直径 60px・画像を横切る） | 約 3.5ms |
| 途中の筆跡を重ねて見せる（`previewMask`） | 1ms 未満 |
| 元に戻す（控えから） | 約 10ms。控えより前まで戻るときは、多くて 約 100ms |
| 書き出し（1024px・ふちなし／ふち付き） | 約 15ms／約 20〜40ms |
| PNG にする | 約 10〜20ms（1024px で 300〜800KB） |

メモリ: 作業用の画像（2048px）が RGBA で 約 16MB、マスクは 1 つ 約 4MB（被写体ごと・選んだマスク・今のマスク・控え 4 個）。書き出したステッカーは、デコードして 1 枚 約 4MB（1024px 四方）。

## 画面を作るときに決めること

デザインのセッションに渡した制約（2026-12-01 に承認されたデザインで決まったこと: 手順は 3 つ、白いふちと影は仕上げと置いた 1 枚ごとに選ぶ（太さは選ばせない）、
棚は 50 枚・1 画面 10 枚まで、予定の詳細にも置ける、シェアのカードには載せない）:

- 1 回目の切り抜きはモデルの読み込みで数秒かかることがある。読み込み中の表示が要る（2 回目からは 0.1 秒ほど）
- 被写体が見つからない・探せないとき（暗い写真・被写体のはっきりしない写真）の表示。戻すのブラシで手で塗って切り抜くこともできる
- 被写体が複数のとき、すべて・タップした被写体をどう選ばせるか（選ぶ／外すを重ねられる）
- ブラシの太さとぼかしの選び方、拡大して手直しするか（拡大するなら、画面の倍率で筆の太さを割って渡す）。元に戻す・やり直し・自動に戻す（筆跡をすべて消す）のボタン
- 白いふちを付けるか・太さ（付けるなら `StickerOutline`）
- 書き出しの長い辺は 1024px。置いたステッカーを画面の幅いっぱいより大きく広げると粗くなるので、拡大の上限を決める（上げるなら `defaultMaxPixelLength`。メモリと相談）
- 何枚まで置けるか（ステッカー 1 枚はデコードして 約 4MB。描くときは画面の大きさに縮めて読む `StickerLibrary.loadImage(fileName:maxPixelLength:)`）

## 実機で確かめること

- Vision の切り抜きの速さ（1 回目・2 回目）と、4800 万画素の写真を読むときのメモリ（作業用の画像は 2048px に縮めて読む）
- ぬい・アクスタ・缶バッジ・推しの写真・複数の被写体・透明な袋に入ったものなど、推し活の写真での切り抜きの質と、手直しで直せるか
- 被写体が見つからない写真（真っ暗・一面の模様など）で `.noSubject` になるか
- 白いふちの見え方（髪の毛のような細いところ、穴を空けたところ）
- 同梱のステッカー: 入れたばかりの端末とアプリを更新した端末で、棚に 4 枚がクマ・ウサギ・ペンライト・うちわの順に並ぶか。消してアプリを開き直しても戻らないか
- 置く画面: 上のバーと、予定の詳細のときに上に出る棚が、時刻の表示・Dynamic Island より下に出て押せるか（#400。Simulator では再現しなかった）。
  棚のステッカー・「置き方を変える」・見本のステッカー・「作る」→「保存して置く」のどれで開いても、ホームと予定の詳細の両方で

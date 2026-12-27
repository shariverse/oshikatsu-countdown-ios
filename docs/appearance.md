# 着せ替え（推し活カウントダウン Plus。背景の写真と推しの写真の飾り）

推し活カウントダウン Plus（有料）で解放する着せ替え。次の 2 つを、それぞれ ON/OFF できる。

- **背景**: 写真を、iPhone の縦の比率（約 9:19.5）に調整して、ホームと予定の詳細の地に敷く。写真は共通の 1 枚と、推しごとに選べる（1.4.0。#335）
- **飾り**: 地に散らしているハートと十字の代わりに、選んだ推しの写真を並べる。濃さと量はスライダーで変え、量をいちばん多くすると地を埋め尽くす（#266）。
  1.4.0 から、写真の形（丸・ハート・星・缶バッジ・チェキ）と並べ方（ならべる・ちらす）を選べる（#353）

1.4.0 から、ホーム画面の**アプリアイコン**の色も、推し色の 12 色から選べる（#336。「アプリアイコン」の節）。
ホームの**カードの見た目**（先頭の予定のカードを推し色・ガラス・推しの写真から選び、一覧のカードも透かせる）も選べる（#348。「カードの見た目」の節）。

AskHub の epic（01M816HSS5D0CG3HJHHEF4XTB3）で作った。

> **Android 版の SPEC（`shariverse/oshikatsu-countdown-android` の `docs/SPEC.md`）には、まだこの仕様が書かれていない。**
> Android 版にも入れる前提なので、この epic が develop に入った後で、このファイルの「仕様」を SPEC に書き写す PR を出す。

## 仕様

### 敷く画面

- 背景の写真と飾りを効かせるのは**ホームと予定の詳細だけ**。課金画面・シェアのカード・テーマの見本・ウィジェット・ライブアクティビティの地は今のまま（`ThemeScreenBackground` は変えていない）
- 予定の詳細では、上の横長の写真の部分には敷かず、写真が地へ溶け始める所（見えている写真の半ば。`EventDetailHeaderLayout.fadeStart`）から下の地にだけ敷く。
  写真の下のほうは透けていく。中身のカードの幅の中は、写真の下にカードの地の色の板（`EventDetailFadeBacking`）を敷くので、写真はカードの地の色へ溶ける（着せ替えの地は写真とカードのあいだに透けない）。
  カードの外（iPad・横向きの左右）では、写真は溶ける所で着せ替えの地（背景の写真・飾り）へつながる。上の写真はスクロールで動くので、その溶け始める所を測って追う（`AppearanceDetailHeaderPosition`）
- カード・推し色の役割・書体・テーマ（`AppTheme.jiraiGothic`）は変えない。ただし、ホームのカードの見た目は「カード」のタブで選んだときだけ変わる（「カードの見た目」の節）
- 背景と飾りの両方を ON にしたときは、暗幕とぼかしを掛けた写真の上に飾りを重ねる
- 背景と飾りは `accessibilityHidden(true)`・`allowsHitTesting(false)` で、読み上げ・押せる範囲・並びを変えず、文字の上に重ねない
- どの背景の写真を敷くかは、画面の推しで決める（「推しごとの背景」）。共通の写真と推しの写真で、暗幕とぼかし・板・上の端の覆いの扱いは変えない
- 背景の写真か飾りを描いているとき（`AppearanceRendering.drawsPhotosOnGround`）は、ホームの地の上に直接描く文字（「この推しの予定はまだありません」・予定が無いときの案内）の後ろに、
  カードの地の色（`surface`）の板を敷く（`AppearanceTextPlate`）。予定の詳細は地の上に文字を置いていない（中身はカードの上）
  - 飾りだけで、出す推しに写真のある推しがいない（テーマの模様のまま）ときも敷く（出す推しを切り替えるたびに案内の見た目が変わらないように）
  - 「これからの予定」などの見出しは、リボンの札（`RibbonLabel`。アクセントの地に `onBrand` の文字）で、自分の地を持つので板を敷かない。
    `onBrand` は `brand` の上で 4.5:1 以上なので（`PaletteContrastTests`）、写真の色や濃さによらず読める（[themes.md](design/themes.md) の「推し活のモチーフ」）
- ホームでは、背景の写真か飾りを描いているとき、いちばん上（飾りの上）で上の端（110pt）を幕の色のグラデーションで覆う（上の半分は不透明度 0.85、そこから消す。`AppearanceStatusBarFade`）。
  幕が薄く、飾りは濃くできるので、写真の色によらずステータスバーの文字（時刻・電池）を読めるようにするため。予定の詳細は上が推しの写真の帯で、スクロールすると素材のバーになるので掛けない

### 背景の写真

- 写真を選ぶ（`PhotosPicker`）と、推しの写真の調整画面を使い回した**約 9:19.5 の縦長の枠**（角の丸い長方形）で範囲を決め、切り抜いた画像だけを保存する（長い辺 2560px まで。詳しくは [photo-crop.md](photo-crop.md) の「長方形の枠」）
- 写真に**ぼかし**と**暗幕**を掛ける。幕の色はライトの外観では地の色（`palette.background`）、ダークの外観では黒
- **暗幕の濃さ**（薄い〜濃い）と**ぼかしの強さ**（なし〜強い）を、それぞれスライダー（0〜100%。5% ずつ）で別々に変える（#268。`AppearanceBackgroundStyle`）。
  背景の推しが見えるよう、いちばん濃く・強くしても幕は 0.6（ライト・飾り OFF）、ぼかしは 10pt までにする（#264）
  - 幕の不透明度（ライト・飾り OFF）= 0.6 × 暗幕の濃さ。ダークは地を暗く保つため 0.1、飾り（推しの丸い写真）を重ねるときは写真の上でも丸い写真が見分けられるよう 0.2 濃くする
  - ぼかしの半径 = 10pt × ぼかしの強さ。0% ならぼかさない

  | 暗幕の濃さ | 幕（ライト・飾り OFF） | 幕（ダーク・飾り OFF） | 幕（ライト・飾り ON） | 幕（ダーク・飾り ON） |
  | --- | --- | --- | --- | --- |
  | 0%（薄い） | 0（幕なし） | 0.10 | 0.20 | 0.30 |
  | 25% | 0.15 | 0.25 | 0.35 | 0.45 |
  | 50%（既定） | 0.30 | 0.40 | 0.50 | 0.60 |
  | 75% | 0.45 | 0.55 | 0.65 | 0.75 |
  | 100%（濃い） | 0.60 | 0.70 | 0.80 | 0.90 |

  | ぼかしの強さ | 0%（なし） | 40%（既定） | 100%（強い） |
  | --- | --- | --- | --- |
  | ぼかしの半径 | 0pt | 4pt | 10pt |

  - 初めは暗幕とぼかしを一緒に変える 3 段階（弱・中・強）だった。今の値はそれと重なるようにしてあり、弱は暗幕 25%・ぼかし 0%、中は暗幕 50%・ぼかし 40%（既定）、強は暗幕 75%・ぼかし 100% と同じ見た目になる
  - 文字の読みやすさは幕では守らない。幕が薄いので、写真が真っ白・真っ黒だと地の上の文字は 4.5:1 を保てない。
    そこで背景の写真か飾りを描いているときは、地の上に直接描く文字の後ろにカードの地の色の板を敷く（「敷く画面」）。本文の色（`onSurface`・`onSurfaceVariant`）は
    カードの地の上で 4.5:1 以上なので（`PaletteContrastTests`）、写真の色や幕の濃さによらず読める。推し色の文字はカードの上に描くので数えない
  - 初めの版（epic）は、板を敷かずに幕だけで 4.5:1 を守っていたため、幕が 0.70〜0.96・ぼかしが 12〜30pt と濃く、弱でも写真がほとんど見えなかった（#264 で今の値にした）
- 縦向きの iPhone では写真で地を覆って中央に置く。地のほうが横に広いとき（iPad・横向きの iPhone）は、写真を画面の高さに合わせて中央に置き、
  左右の余りは同じ写真の強いぼかし（60pt）で埋める。左右の余りが 1pt 未満なら覆う側にする
- 写真は画面の大きさ × 画面の倍率（上限 2560px）に縮めて、メインアクターの外で読む。回転・iPad の分割で読む大きさが変わったら読み直し、その間は今の写真を出したままにする
  - 写真が替わったとき（差し替え・ホームの絞り込みで推しの写真と共通の写真が替わったとき）も、新しい写真を読むまで前の写真を出したままにする（地の色へ戻ってちらつかないように）

### 推しごとの背景（1.4.0。#335）

- 背景の写真は、**共通**の 1 枚（今までの背景の写真）と、**推しごと**の写真を持つ。推しごとの写真も、共通の写真と同じ縦長の枠で調整して取り込む。暗幕とぼかし・背景の ON/OFF は全体で 1 つ
- どの写真を敷くかは、画面の推しで決める（`AppearanceRendering.init(settings:isPlusUnlocked:oshiID:)`）。その推しの写真があればそれ、無ければ共通の写真。どちらも無ければ標準の地
  - **ホーム**: 推しで絞り込んでいるときは、その推し。絞り込んでいない（すべて）ときは推しを決めない（共通の写真）
  - **予定の詳細**と、そこから開く**シェアのカード**: その予定の推し。推しなしの予定は推しを決めない（共通の写真）
- Plus でなければ、今までどおり標準（推しの写真があっても敷かない）。背景を OFF にしていれば、推しの写真があっても敷かない
- ホームで絞り込みを切り替えると、その場で写真が替わる。読む間は前の写真を出したままにする

### 飾り（推しの写真）

- **形**（1.4.0。#353。既定は丸）: 推しの写真を、選んだ形にして並べる（`OshiPhotoDecorationShape`・`OshiPhotoDecorationSprite`）。デザイン案 B2 の「模様」は飾り OFF と同じなので、形の選択肢には入れない

  | 形 | 見た目 |
  | --- | --- |
  | 丸（`circle`） | 丸く切り抜いた写真（1.3.0 からの見た目） |
  | ハート（`heart`） | ハートの形に切り抜いた写真。形はアプリアイコンのハート（`AppIconHeart`）と同じ |
  | 星（`star`） | 五芒星（内側の角は外側の 0.45 倍）に切り抜いた写真 |
  | 缶バッジ（`canBadge`） | 丸い写真に、推し色の輪（太さは直径の 1/16。地の上の線と同じ `OshiColor.text(in:)`）・左上のツヤ・下への薄い影。ホームの缶バッジ（`canBadgeStyle(color:size:)`）と同じ割合 |
  | チェキ（`cheki`） | 白い枠（角は少し丸く、ごく薄い縁）に写真、下の余白の右に推し色のハート、下への影。ホームのチェキ（`ChekiPhoto`）と同じ割合（縦長 84:106。枠の高さを丸の直径にそろえる） |

  - 缶バッジの輪の色は、ホームの缶バッジと同じく推し色を地の上の線に使う色（ライト・ダークで変わる）。デザイン案のキャンバスは白い輪だが、ホームの缶バッジにそろえた
- **並べ方**（1.4.0。#353。既定は「ならべる」）（`OshiPhotoDecorationLayout.items(in:amount:arrangement:)`）
  - **ならべる**（`grid`）: 写真を、行ごとに間隔の半分ずつずらした**互い違いの並び**（六角形の詰め方）で地に並べる。どの写真も同じ大きさで傾けない。
    一定の大きさで並べるので、iPad の広い画面では写真が増え、大きさは変わらない。丸どうしは重ならない（チェキは量が多いと角が少し重なる）
  - **ちらす**（`scatter`）: ならべるときの枠ごとに、位置を間隔の ±30%（縦横それぞれ）、大きさを 0.8〜1.2 倍、傾きを ±18° 散らす。
    値は決まった種と枠の行・列から決める（`OshiPhotoDecorationLayout.unitRandom`。SplitMix64 の仕上げ。`Hasher` は起動ごとに変わるので使わない）ので、描くたびに変わらず、画面の大きさや向きが変わっても同じ行・列の枠は同じ散らし方のまま。
    ならべるときの枠から間隔の 30% までしか動かさないので、地のどこでも同じ密度になる（iPhone・iPad・横向きで偏らない）。量 1 では枠どうしが少し重なる
  - どちらの並べ方も、推しの写真の割り当て（下の「出す推し」）は、ならべるときの行と列で決める
- **量**（0〜100%。既定は 25%）で、写真の枠（形を収める正方形。丸の直径）と間隔を変える。直径は 32pt から 64pt、同じ行のとなりの枠との間隔は 128pt から 64pt に、量に比例して変える（下の表は、ならべるときの丸）

  | 量 | 直径 | 間隔 | 地を覆う割合（およそ） |
  | --- | --- | --- | --- |
  | 0%（少なめ） | 32pt | 128pt | 6% |
  | 25%（既定） | 40pt | 112pt | 12% |
  | 50% | 48pt | 96pt | 23% |
  | 75% | 56pt | 80pt | 44% |
  | 100%（埋め尽くす） | 64pt | 64pt | 91%（丸どうしが接する） |

  - 初めの版は十字とハートの位置に置いていた（直径 25〜40pt、地のおよそ 9%）。量を変えられるよう、今の並びにした
- **濃さ**（丸い写真の不透明度。10〜100%。既定は 40%）。初めの版は 0.15 で薄すぎたので濃くした。どの濃さでも地の上の文字は板の上に描く（「敷く画面」）
- スライダーの値は 5% ずつに丸める（`Slider` の `step` は目盛りの点が騒がしいので使わない）。値は百分率で出し、読み上げの値も百分率
- **出す推し**: 推しごとに選べる。既定はすべての推し（新しく登録した推しも出す）。選んだ推しのうち、写真を登録した推しを、推しの並び（推しの一覧の順）で**順にくり返して**割り当てる。
  斜めにずらして割り当てるので、推しが 3 人以上なら、となり合う丸はどれも別の推しになる（2 人なら同じ行の左右だけが別の推し）
  - 写真の無い推しも選んでおける（写真を登録すると飾りに出る）。着せ替えの画面では「写真がありません」を添える
  - 出す推しに写真のある推しが 1 人もいなければ、テーマの模様（ハート・十字）のまま。読めなかった写真の推しは飛ばす
- 写真はいちばん大きい枠（量 100% でちらしたときの 64pt × 1.2 = 76.8pt）× 画面の倍率に縮め、形・枠・ツヤ・影まで描いた画像（スプライト。形の外は透明）にしてメインアクターの外で読む（`OshiPhotoDecorationSprite`）。
  量 100% の iPad では写真が数百になるので、描くたびに切り抜いたり影を描いたりしない。缶バッジとチェキの画像は影の分（枠の一辺の 14%）だけ広い
  - 画像を作り直すのは、推しの写真・出す推し・形・画面の倍率が変わったとき（缶バッジとチェキは外観のライト・ダークも）。並べ方・濃さ・量では作り直さない。作り直す間は前の画像を前の形のまま描く
  - 写真はすべて 1 枚の `Canvas` に描き、まとめて濃さの不透明度にする（ちらす・チェキで重なっても、重なったところだけ濃くならない）。地はスクロールしないので、ホームのスクロールでは描き直さない

### カードの見た目

1.4.0 で足した（#348。画面デザイン案 B3）。

- ホームの先頭の予定のカード（チケットのカード）の見た目を 3 つから選ぶ（`AppearanceCardLook`）。既定は推し色（今までの見た目）
  - **推し色**: 推し色の塗り（今までのまま）
  - **ガラス**: 後ろの背景の写真・飾り・テーマの模様を小さくぼかして（10pt）映し、推し色の色ガラス越しに見る形にする（推し色の塗りを掛け合わせる。下の「文字の読みやすさ」）。
    縁取りは外の線だけにする（内の細い線は透けた後ろの上でうるさいため）
  - **推しの写真**: その予定の推しの写真をカードの地に敷き、下ほど濃いグラデーションを重ねて、文字は白のまま。チェキは載せない（同じ写真が重なるため）。縁取りは外の線だけ。
    写真はカードを埋めるよう拡大し、横はまん中、縦は上から 22% の位置を合わせる（`AppearanceCardPhotoFraming`）。推しがいない・写真の無い予定は推し色に戻す（`AppearanceCardLook.resolved(for:)`）。
    写真を読むまでと読めないときは、推し色の塗りにグラデーションを重ねたまま
- **透け具合**（0〜100%。既定 40%）: ガラスのカードと、透かした一覧のカードに効く。どちらも無い（推し色か推しの写真で、一覧も透かさない）ときは、値を見せたまま押せなくする
- **一覧のカードも透かす**（既定 OFF）: ホームの予定の一覧のカード（「これからの予定」「終わった予定」）の地を、後ろを小さくぼかして（12pt）カードの地の色を半透明に重ねたものにする。縁取りは外の線だけ。
  先頭のカードの見た目とは別に選べる
- **ぼかし**（#368）: ガラスと透かした一覧のカードは、ホームの地（`AppearanceScreenBackground`）をカードの中に同じ位置で描き直してぼかす（`AppearanceCardBackdropView`）。
  ホームと見本のホームが地を敷くときに（`appearanceHomeBackground(rendering:oshis:photos:ignoresSafeArea:)`）、地の範囲を測って Environment（`\.appearanceCardBackdrop`）に入れ、
  カードは自分の位置との差だけ地をずらす。描き直す地はぼかすので、写真と飾りは 1 倍の大きさで読む。地を敷く画面の外では、テーマの地をぼかす
  - 初めの版（#356）は `Material`（`.ultraThinMaterial`）でぼかしていた。`Material` は後ろを強くぼかして灰色・白の膜を重ねるので、後ろの写真の色が混ざって濁り、
    形も消えて、透けているのではなく、くすんだ色の板に見えた。さらにガラスは黒を重ねていたので、透け具合を上げるほど灰色の煙のようになった
- **文字の読みやすさ**（`AppearanceCardContrast`）: カードの後ろには背景の写真・飾り・テーマの地のどれもが来るので、後ろがどんな色（真っ白から真っ黒まで）でも、
  カードの上の文字が 4.5:1 以上になるよう、文字の後ろ（カードの地）を自動で濃くする。背景の写真も飾りも無い（標準の地の）ときも同じ規則で描く
  - ガラス: ぼかした後ろを白へ寄せてから、推し色の塗りを掛け合わせる（乗算。`AppearanceCardContrast.glassGround`）。白へ寄せる割合（白の不透明度）は、透け具合 0% で 1（推し色の塗りのまま）、100% で 0.2（後ろが真っ黒でも推し色の塗りの明るさを 2 割残す）。
    地はどのチャンネルも推し色の塗りより明るくならないので、後ろがどんな色でも、白い文字は推し色の塗りの上（4.5:1 以上。`PaletteContrastTests`）と同じかそれ以上に読める。黒は重ねない。
    後ろの明暗と色の違いは推し色の濃淡として映り、透け具合を上げるほど強く映る（既定の 40% で、後ろが黒のところは推し色の塗りの 68% の明るさ、100% で 20%）
  - 推しの写真: グラデーション（#0A0408）の濃さはデザイン案の上 0.6・まん中 0.3・下 0.78 のうち、写真が真っ白でも白い文字が 4.5:1 以上になる濃さ（0.55）より薄いところをそこまで濃くする（上 0.6・まん中 0.55・下 0.78）
  - ガラス・推しの写真の札（「ピン留め」・予定の種類）は、白ではなく黒を薄く（0.2）重ねる（白を重ねると文字の後ろが明るくなるため）
  - 一覧のカード: カードの地の色の不透明度を、透け具合の不透明度と、後ろが白でも黒でも本文と補助テキストが 4.5:1 以上になる下限の濃いほうにする（下限はライトで約 0.7、ダークで約 0.76）。
    推し色の残り日数（これからの予定）は、透かした地では 4.5:1 を保てないので、カードの地の色の札（カプセル）に載せる。「今日！」の札・終わった予定の「N 日前」（補助テキストの色）はそのまま
  - 地の色はどのチャンネルも後ろの色のチャンネルについて増える（減らない）ので、明るさがいちばん大きいのは後ろが白、いちばん小さいのは後ろが黒のとき。
    両方で 4.5:1 以上で、文字より明るいか暗いかがそろっていれば、どの色の後ろでも 4.5:1 以上になる
- 効くのは**ホームだけ**（と着せ替えの見本・全画面の試着のホーム）。予定の詳細・シェアのカード・ウィジェット・推しの一覧のカードは変えない。
  ホーム（`HomeScreen`）と見本のホーム（`AppearanceHomePreview`）が Environment（`\.appearanceCardStyle`）に入れ、`FeaturedEventCard`・`HomeSection`・`HomeEventRow` が読む
- **Plus の扱い**: Plus でない人も選べ、見本に映り、保存する（試着）。ホームに効くのは Plus の人だけ。解約・期限切れで推し色に戻し、選んだ見た目は消さない
- 読み上げは変えない（地は `accessibilityHidden(true)`）。見本の読み上げの値には、既定から変えているときだけ「カードの見た目 ガラス、透け具合 40%、一覧のカードも透かす」のように足す（ホームの見本だけ）

### アプリアイコン

1.4.0 で足した（#336。画面デザイン案 B5）。

- ホーム画面のアプリアイコンの色を、推し色の 12 色（`OshiColor`）から選ぶ。図柄（白いハート）・影・透け方は今のアイコンのまま、地の色だけを替える。
  ピンク（#C8326A）が今のアイコン（主アイコン `AppIcon`）で既定。ほかの 11 色は代替アイコン（`AppIcon-Red`・`AppIcon-Orange`・…・`AppIcon-Black`）
- ダークの外観のアイコンも 12 色ぶん用意する。今のアイコンと同じく、暗い地に淡い推し色のハート。OKLCH で、地は明るさ 0.19・彩度は推し色の 0.18 倍（0.035 まで）、
  ハートは明るさ 0.84・彩度は推し色の 0.8 倍（0.095 まで）、色相は推し色のまま（ピンクは今のアイコンの値のまま）。ティント・クリアの外観は、システムが図柄から作る（今のアイコンと同じ）
- **Plus の扱い**: Plus でない人も色を選べ、着せ替えの画面の見本に映り、選んだ色は保存する（試着）。ホーム画面のアイコンを替えるのは Plus の人だけ
  - Plus で色を選ぶと、その場でホーム画面のアイコンを替える（`UIApplication.setAlternateIconName`）。替えるたびに、システムが利用者に知らせる
  - 解約・期限切れで Plus が使えなくなったら、主アイコン（ピンク）に戻す。選んだ色は残し、また Plus になったら（買い直し・購入の復元）その色に戻す
  - システムの知らせが出るので、替えるのは「出したいアイコン」が今のアイコンと違うときだけ（`AppIconRule.request(desired:current:supportsAlternateIcons:)`）。
    出したいアイコンは、Plus が使えれば選んだ色、使えなければ主アイコン（`AppIconRule.iconName(selected:isPlusUnlocked:)`）
  - 合わせるきっかけは、色を選んだとき・Plus の状態が変わったとき・アプリが前面に来たとき（裏にいる間に期限が切れたとき）。アイコンを替えられるのは前面にあるときだけなので、前面にある間だけ合わせる
  - 替えている間に色を続けて選んだら、替え終わってからいちばん新しい色に 1 回だけ替える。替えられなかった色は、選び直すまで替え直さない（前面に来るたびに試し続けない）
  - 起動の直後の Plus の状態は、前に決めた結果（App Group の `PlusStatusStorage`）なので、起動のたびにアイコンが戻って替わり直すことはない
- 端末が代替アイコンを使えない（`supportsAlternateIcons` が false）ときは替えない
- ウィジェット・ホーム画面の表示名（「推し活カウント」）・課金画面・通知のアイコンの見た目は変えない（通知のアイコンはシステムがアプリのアイコンから描く）

### 設定と保存

- 設定はアプリ全体で 1 つ。アプリだけの UserDefaults（`AppStorageKey`。`PrivacyInfo.xcprivacy` の CA92.1）に置く

  | キー | 中身 | 既定 |
  | --- | --- | --- |
  | `appearanceBackgroundEnabled` | 背景の写真を敷く | ON |
  | `appearanceDecorationEnabled` | 飾りを推しの写真にする | OFF |
  | `appearanceBackgroundScrim` | 暗幕の濃さ（0〜1） | 0.5 |
  | `appearanceBackgroundBlur` | ぼかしの強さ（0〜1） | 0.4 |
  | `appearanceBackgroundPhoto` | 背景の写真のファイル名 | 無し |
  | `appearanceDecorationOpacity` | 飾りの濃さ（0.1〜1） | 0.4 |
  | `appearanceDecorationAmount` | 飾りの量（0〜1） | 0.25 |
  | `appearanceDecorationExcludedOshis` | 飾りに出さない推しの id（UUID の文字列の配列） | 空（すべての推しを出す） |
  | `appearanceDecorationShape` | 飾りの形（`OshiPhotoDecorationShape` の生の値: `circle`・`heart`・`star`・`canBadge`・`cheki`。知らない値は丸） | `circle` |
  | `appearanceDecorationArrangement` | 飾りの並べ方（`OshiPhotoDecorationArrangement` の生の値: `grid`・`scatter`。知らない値はならべる） | `grid` |
  | `appearanceOshiBackgroundPhotos` | 推しごとの背景の写真（推しの id の UUID の文字列 → ファイル名の辞書。写真を選んだ推しだけ） | 無し |
  | `appearanceAppIcon` | ホーム画面のアプリアイコンの色（`OshiColor` の生の値。知らない値はピンク） | `pink` |
  | `appearanceCardLook` | ホームの先頭の予定のカードの見た目（`AppearanceCardLook` の生の値。知らない値は推し色） | `oshiColor` |
  | `appearanceCardTransparency` | ガラスのカードと透かした一覧のカードの透け具合（0〜1） | 0.4 |
  | `appearanceCardListTranslucent` | ホームの予定の一覧のカードも透かす | OFF |

- 範囲の外の暗幕・ぼかし・濃さ・量は範囲に収め、UUID でない id は読まない。出さない推しの id は、推しを切り替えたときに、もういない推しの分を外す
- 推しごとの背景の写真は、推しの id が UUID として読め、ファイル名が写真の置き場所の中を指す項目だけを読む。1 つも無ければキーを消す
- 前の版（TestFlight）の強さ `appearanceIntensity`（`weak`・`medium`・`strong`）が残っていて、暗幕とぼかしのキーが無ければ、同じ見た目になる位置に読み替える
  （弱: 暗幕 0.25・ぼかし 0、中: 0.5・0.4、強: 0.75・1）。設定を書くときに `appearanceIntensity` を消す

- 背景の写真のファイルは推しの写真と同じ置き場所（`OshiPhotoLibrary`。App Group のコンテナ）に置く。**SwiftData のスキーマは変えていない**
- 背景の写真（共通・推しごと）を差し替える・外すときは、その写真の前のファイルだけを消す（ほかの推しの写真と共通の写真は残す）
- **推しを削除したら、その推しの背景の写真と設定を消す**（`OshiEditing.delete(oshiID:)` が `AppearanceStore.removeBackgroundPhoto(for:)` を呼ぶ。削除に失敗したら消さない）。
  共通の背景の写真とほかの推しの写真は消さない。推しの写真（アイコン）の差し替え・外すでは、背景の写真を消さない
- Plus でない人も、写真を選んで設定を保存できる（試着）。Plus を買ったらそのまま使う
- 解約・期限切れで Plus が使えなくなったら、標準の見た目に戻す。選んだ写真と設定は消さない（推しごとの写真も。また使えるようになったら戻る）

### 設定画面の「着せ替え」の行と、着せ替えの画面

- 設定画面の Plus の行の下に「着せ替え」の行を置き、押すと着せ替えの画面を開く。
  Plus の行と同じく `PlusEntryPolicy.showsEntry(in:)` で出す。1.3.0 から App Store 版でも出す（それまでは開発版と TestFlight だけ。#284）
- 着せ替えの画面は、**推しの帯**・**見本の舞台**・**設定のトレー**に分ける（1.4.0 で見本の舞台とトレーに作り直し（#323）、1.5.0 で推しの帯と見本のタップを足した（#387）。
  デザインは 1.5.0 のキャンバスの B0〜B5）。見本はスクロールする設定の外に置き、どの設定を変えているときも見える。
  見本とトレーに場所を空けるため、開いている間はタブバーを隠す
- バーの右に Plus の案内を置く。Plus でない人には課金画面を開く「Plus で使う」（`openPlusPaywall`）、Plus の人には使えていることの印（「Plus」。読み上げは「Plus をお使いいただけます」）。
  iOS 26 のバーが項目の後ろに敷くガラスの地は外す（自分で地を描くボタンと、押せない印のため）

#### 推しの帯

- どの推しの着せ替えを変えるかを、画面の 1 か所で選ぶ（`AppearanceOshiBand`）。「すべて」（共通。人の記号）と、推しの並びの推し（丸い写真と名前）を横に並べる。推しがいなければ出さない
- 縦向きの iPhone では見本の上、iPad・横向きでは設定の列のいちばん上（見出し「着せ替える推し」を添える）に置く
- 選んでいる推しはアクセントの塗りで示す。その推しだけの着せ替えがある推しには右上に点を付ける（`AppearanceSettings.hasOwnAppearance(for:)`。今は背景の写真。「すべて」は共通の背景の写真）
- 推しごとのタブ（背景・ステッカー）は、選んでいる推しの分を変える。全員共通のタブ（飾り・カード・アイコン）は、推しを選んでいても全員に効く（タブの下の札で示す）
- 選んでいる推しは見本にも映す（下の「見本の舞台」）。選んでいる推しは着せ替えの画面が持ち（タブを替えても残る）、トレー・見本・全画面の試着に渡す。選んでいた推しが消えたら「すべて」に戻す
- 背景の写真を読んでいる・取り込んでいる間は、帯を替えられない（選んだときの推しに取り込む）
- 読み上げはホームの「推しで絞り込む」と同じ形にする（帯の名前は「着せ替える推し」、名前で読むボタン。選んでいる推しは選択中、点のある推しは値に「推しの着せ替えあり」（「すべて」は「共通の着せ替えあり」））。
  UI テストの口は `appearance.oshi.common`・`appearance.oshi.<推しの並びの番号>`

#### 見本の舞台

- 見本は 3 つ（`AppearancePreview.Kind`）。**ホーム**・**予定の詳細**・**シェア**（シェアのカード）。どれも実際の部品で組み、選んだ写真・ON/OFF・暗幕とぼかし・飾りを、Plus によらずその場で映す（試着）
  - ホーム: ホームの部品（絞り込み・先頭のカード・予定の行）と、ホームの地（`AppearanceScreenBackground`）
  - 予定の詳細: 中身のカード（`EventDetailCard`）と、予定の詳細の地（`AppearanceDetailBackground`。上の写真が溶け始める所より下にだけ敷く）。
    上の写真の高さ・カードの重なり・写真の溶かし方は、`EventDetailScreen` と同じ `EventDetailHeaderLayout` から引く。残りの時・分・秒は 1 秒ごとに数える
  - シェア: シェアのカード（`ShareCardView`）。背景の写真だけを地に使う（`ShareCardStyle.appearance(_:)`）。暗幕とぼかし・飾りは関わらない
  - ホームと予定の詳細は 390 × 845pt で組み、画面の大きさに合わせて縮める（`AppearancePhoneFrame`）。中の文字は標準の大きさのまま。シェアのカードは 360pt 四方を、収まる大きさに縮める
  - 予定があれば先頭の予定を、無ければ見本の推しと予定を出す。予定の詳細とシェアのカードの見本も、ホームの見本の先頭のカードと同じ予定を出す（`AppearancePreview.featuredItem(of:)`）
  - 推しの帯で推しを選んでいるときは、ホームの見本をその推しで絞り込み（絞り込みの選択にも映す）、予定の詳細とシェアのカードの見本にその推しの予定を出す。
    その推しに予定が無ければ、見本の先頭の予定（ピン留めのライブ）をその推しの予定として出す（`AppearancePreview.content(events:oshis:selectedOshiID:today:now:locale:)`）。「すべて」なら絞り込まない
  - どの背景の写真を映すかは、実際の画面と同じ規則で見本ごとに決める（ホームは絞り込んでいる推し、予定の詳細とシェアのカードは出す予定の推し。`AppearancePreview.backgroundOshiID(of:content:)`）。
    全画面の試着も同じ
- 見本を横に並べ、まん中の見本を大きく見せて、となりの見本を薄く小さくのぞかせる（`AppearancePreviewCarousel`）。見本を替えるのは、**見本の外側の横のスワイプ**と、見本の下の**切り替え**（「ホーム」「予定の詳細」「シェア」。`AppearancePreviewSwitcher`）。
  見本の上の横のスワイプでは替えない（見本を押す面が指を取る。見本の並びにも、画面を戻す操作にも渡さない）
  - どの見本も、並びの上ではホームの見本と同じ幅にそろえる（どの見本もまん中で止まる）。幅の広いシェアのカードは、その幅からはみ出して描き、となりの見本に重ならないよう、はみ出す幅だけよける
    （`AppearancePreviewLayout.carouselOffset(of:selected:)`。シェアのカードがとなりにのぞくときはカードを右へ、シェアのカードを映しているときはほかの見本を左へ）
  - 速く払っても、となりの見本までで止める
- 切り替えのとなりに「全画面」を置き、全画面の試着を開く。切り替えと「全画面」が幅に収まらないとき（長い訳・大きな文字・左の細い列）は、「全画面」を記号だけにし、それでも収まらなければ切り替えも記号にする。
  この行の文字は `accessibility1` までしか大きくせず、長押しで大きく表示する
- 見本の中の予定や絞り込みは反応しない（`allowsHitTesting(false)`）。まん中の見本の上に、見本と同じ範囲で重ねるもの（`AppearancePreviewOverlay`）:
  - **見本を押す面**: 押した所を変えるタブを開く（先頭のカード → 「カード」、置いたステッカー → 「ステッカー」、それ以外の地 → 「背景」。`AppearancePreviewRegion`）。
    ステッカーを押したときは、あわせて置く画面（`StickerPlacementScreen`）を開く。行き先は、映している見本の画面（予定の詳細ならその画面、ほかはホーム）× 推しの帯で選んだ推し。
    先頭のカードの範囲は、ホームの見本が知らせる（`AppearancePreviewRegionKey`。縮めた見本の上の範囲）。置いたステッカーをすべて囲む範囲は、まん中の見本（ホーム・予定の詳細）の地の層が知らせる
    （`StickerGroundLayer`。見本の並びがまん中の見本にだけ `\.reportsStickerRegion` を入れる）。カードはステッカーより手前なので、カードの範囲を先に見る
  - **点線**: 今のタブが変える所を点線で囲み、その所の名前の札を添える（`AppearanceEditorTab.highlightedRegion`。背景と飾りは地（見本の縁の少し内側）で札は「ミナトの背景」「共通の背景」「飾り」、カードは先頭のカード（カードの少し外側）で札は「先頭のカード」、
    ステッカーは置いたステッカーをすべて囲む範囲（少し外側。置いていなければ囲まない）で札は「ミナトのステッカー」「共通のステッカー」（推しを選んでいても、その推しの置き方が無くて共通のステッカーが映っているときは「共通のステッカー」））
  - **「試着中」の札**: Plus でない人の見本の上の端に置く（アイコンの見本にも）
  - **効かない見本の案内**: 今のタブの設定が映らない見本（ステッカー・飾り × シェア、カード × 予定の詳細・シェア。`AppearanceEditorTab.notice(for:)`）では、見本を暗い幕（不透明度 0.66。見本が真っ白でも白い文字が 4.5:1 以上）で覆い、
    タブの記号・見出し（「飾りはシェアのカードに映りません」など）・理由と「ホームで見る」を出す。「ホームで見る」でホームの見本にする。見本が小さくて収まらなければ、理由を外し、それでも収まらなければ見出しも外す
- 見本は読み上げでは 1 つの要素（見本を押す面）にし、名前で映している見本（「ホームの見本」「予定の詳細の見本」「シェアのカードの見本」）を、
  値で映しているものを伝える（推しの背景の写真を映しているときは「推しの背景の写真あり」。Plus でない人には先に「試着中」）。シェアのカードの見本は、背景の写真があるかだけを伝える。
  見本を押してタブを開く操作は、見本の操作「背景を変える」（ホームの見本は「カードを変える」も、ホームと予定の詳細の見本は置く画面を開く「ステッカーを置く」も）にする。
  この要素は、見本の並びそのものではなく、まん中の見本に重ねた面に付ける（並びに付けると、画面の外まで続く並びの幅が要素の大きさになる）
- スライダーは動かしている間も、値が変わるたび（5% ごと）に見本に映す。暗幕・ぼかし・飾りの濃さ・量だけが変わったときは写真を読み直さず、
  背景の写真の ON/OFF でも飾りの推しの写真を読み直さない（模様に戻ってちらつかない）

#### 並べ方

並べ方と見本の大きさは `AppearancePreviewLayout` が、ナビゲーションバーを除いた中身の大きさから決める。

- 幅の狭い画面（縦向きの iPhone、iPad の狭い分割・スライドオーバー）: 見本の上に推しの帯、見本を上のまん中に大きく置き、その下に設定のトレーを置く。
  見本の高さは、推しの帯の高さ（測った高さ。`reservedTopHeight`）を除いた中身の高さの 42%（120〜480pt）。いちばん小さい iPhone（SE）でも、トレーに 240pt を残す
  - トレーの上の端のつまみ（`AppearanceTrayHandle`。`appearance.trayHandle`）を引き上げるか押すと、見本を 26% まで小さくして設定を広げる。下げるか押すと戻す。見本は隠さない。タブの上でも引ける
- 幅の広い画面（幅 700pt 以上か、横長で幅 480pt 以上。iPad・横向きの iPhone）: 見本を左の列、設定のトレーを右に並べる（B5）。見本は列の高さに収め、幅は 280pt・画面の幅の 40% まで。
  トレーは角の丸い板（26pt）にし、いちばん上に推しの帯を置く。見本は今どおりスマートフォンの縦の画面（iPad の画面そのものではない）
- アクセシビリティの大きな文字: 見本は隠さず、中身の高さの 30%（トレーを引き上げている間は 22%）までに小さくして、行が高くなった設定に場所を譲る。切り替えの行は高くする
- 回転などで並べ方が変わっても、見本とトレーは作り直さない（`AnyLayout`。スクロールの位置と読んだ写真を保つ）。
  見本の大きさが変わると、横に送る並びのスクロールの位置が前の大きさのまま残るので、新しい並びになってから映している見本へ送り直す

#### 設定のトレー

- カードの地の色の板で、見本の下に置くときは上の角を丸める。上にタブ（`AppearanceEditorTab`）と、タブの下の札（`AppearanceEditorEffects`）を並べ、その下に選んだタブの設定をスクロールで出す（`AppearanceEditorTray`）
- タブの並びは「背景・ステッカー・飾り・カード・アイコン」。タブを足すときは、`AppearanceEditorTab` に case を足し、
  タブごとの決まり（`scope`・`effects`・`notice(for:)`・`highlightedRegion`・`isInUse(settings:oshiID:)`）を書き、`AppearanceEditorTray` の `content(of:)` に中身を足す。
  推しごとのタブの中身には、推しの帯で選んでいる推し（`editingOshiID`）を渡す
  - 使っているタブ（背景が ON で写真がある・選んだ推しの画面にステッカーを置いている・飾りが ON・カードを推し色から変えた・アイコンをピンクから変えた）には右上に点を付け、読み上げの値は「使用中」
  - 推しの帯の点（その推しだけの着せ替えがある）は、その推しの背景の写真か、その推しのステッカーの置き方（ホームか予定の詳細）があるとき（「すべて」は共通の写真か共通の置き方）
  - とても大きな文字では、タブを記号だけにし、名前は読み上げと長押しの大きな表示で伝える
- タブの下の札: 効く画面（ホーム・予定の詳細・シェア。アイコンはホーム画面）を記号と名前で並べ、効かない画面は薄くして打ち消し線を引く。右端に、推しごとのタブなら「ミナトの分」（「すべて」なら「共通の分」）、全員共通のタブなら「全員共通」。
  幅に収まらなければ横に送る。読み上げは 1 つの要素（名前は「効く画面」、値は効く画面とどの推しの分か）。UI テストの口は `appearance.effects`
  - 全員共通のタブで推しを選んでいるときは、タブの中身のいちばん上に「ミナトを選んでいても、飾りはすべての推しの画面に効きます」などを添える
- 「背景」のタブ（`AppearanceBackgroundSettings`）: 背景の ON/OFF（「ON/OFF と暗幕・ぼかしは全員共通です」を添える）、推しの帯で選んでいる推しの写真の行、写真を選ぶ／変える・写真を外す、
  暗幕の濃さ（薄い〜濃い）とぼかしの強さ（なし〜強い）のスライダー。写真を選び直したら背景を ON にする。背景が OFF のときもスライダーの値は見せ、押せなくする
  - 写真の行は、写真の小さな見本（縦長。無ければ ＋）と名前（「ミナトの背景」・「共通の背景」。推しがいなければ「背景の写真」）。推しがいれば、「すべて」なら「共通の写真は、推しで絞り込んでいないホームと、写真を選んでいない推しの画面に敷きます」、
    推しなら「この推しで絞り込んだホームと、この推しの予定の詳細・シェアのカードに敷きます。選んでいなければ、共通の写真を敷きます」を添える。読み上げは 1 つの要素で、値は「背景の写真あり」「背景の写真なし」（`appearance.backgroundPhoto`）
  - 写真を選ぶ／変える・外すは、推しの帯で選んでいる推し（「すべて」なら共通）の写真に効く
- 「ステッカー」のタブ（`StickerShelfTab`。`OshiCon/Screens/Sticker/`）: 推しの帯で選んだ推しの分の置いた枚数（「ホーム 4 / 10 · 予定の詳細 3 / 10」）と「置き方を変える」、
  作ったステッカーの棚と「作る」。棚のステッカーを押すと、そのステッカーを足して置く画面を開く。長押しの「棚から削除」は確かめてから消す（置いたものも消える）。
  置く画面・作る画面は着せ替えの画面（`AppearanceSettingsScreen`）が全画面で開く。効く画面はホームと予定の詳細で、シェアは効かない（札）。仕組みは `docs/sticker.md`
- 「飾り」のタブ（`AppearanceDecorationSettings`）: 飾りの ON/OFF、形の選択、並べ方の切り替え、濃さ（薄い〜濃い）と量（少なめ〜埋め尽くす）のスライダー、飾りに出す推し。飾りが OFF のときも値は見せ、押せなくする
  - 形の選択（見出し「飾りの形」）: 5 つの形を横に並べる。どれも、飾りに出す推しのうち写真のある先頭の推しの写真をその形にした小さな絵（実際の飾りと同じ描き方）と名前で、写真のある推しがいなければ推し色の 1 色で描く。
    選んでいる形はアクセントの色の線と太字。大きな文字で並びきらなければ横に送る。読み上げは形の名前のボタンで、選んでいる形に「選択中」が付く（`appearance.decorationShape.<形の生の値>`）
  - 並べ方の切り替え: 「並べ方」の右に「ならべる」「ちらす」を並べ、選んでいるほうをアクセントの塗りで示す（見本の切り替えと同じ形）。幅が足りなければ名前の下に置く。
    読み上げは並べ方の名前のボタンで、選んでいるほうに「選択中」が付く（`appearance.decorationArrangement.<並べ方の生の値>`）
  - 飾りに出す推しは、推しごとの切り替え（丸い写真と名前）を横に並べる。出す推しには印を付け、出さない推しは薄くする。写真の無い推しは「写真がありません」を添える。推しがいなければ出さない。
    読み上げと UI テストには、名前の付いたスイッチとして見せる（`accessibilityRepresentation`）
- 「カード」のタブ（`AppearanceCardSettings`）: 見た目の 3 つのボタン（小さな見本と名前。選んでいる見た目はアクセントの色の線と太字。大きな文字では縦に並べる）、
  透け具合のスライダー（透けない〜よく透ける）、「一覧のカードも透かす」のスイッチ、注記（「透かしても、文字の後ろは自動で濃くして読みやすさを保ちます」。推しの写真を選んでいるときは「推しの写真の無い予定は、推し色で出します」も）。
  見本は 1 位の推しのうち写真のある推し（いなければ 1 位の推し）の推し色と写真で描く
  - 予定の詳細・シェアの見本を出しているときは、見本の上に効かないことの案内と「ホームで見る」を出す（1.4.0 までは、このタブを開くとホームの見本に替えていた）
- 「アイコン」のタブ（`AppearanceIconSettings`）: 推し色の 12 色のアイコンを 6 列の格子に並べ（一辺は 64pt まで）、押した色を選ぶ。選んでいる色はアクセントの輪で囲む。下に説明の文を添える。
  読み上げは色の名前（`OshiColor.label`）のボタンで、選んでいる色に「選択中」が付く
  - このタブを開いている間は、見本の舞台（ホーム・予定の詳細・シェア）の代わりに、アイコンの見本（`AppearanceIconPreview`）を同じ場所・同じ大きさに置く（タブを替えてもトレーの高さは変わらない）。
    選んでいる色のアイコンを大きく（ライトの外観。132pt まで）、その下にホーム画面の表示名（言語ごとの `CFBundleDisplayName`）、ライトとダークの外観のアイコンを小さく並べる。
    大きさは舞台の大きさから決める（`AppIconPreviewMetrics`）。読み上げでは 1 つの要素（名前は「アイコンの見本」、値は色の名前）
  - アイコンの見本は、アセットカタログのアイコン（`.icon`）をアプリから画像として読めないので、同じ図柄を SwiftUI の図形で描く（`AppIconImage`。ハートは `heart.svg` と同じ形と大きさ）
  - 選んでいるタブは画面（`AppearanceSettingsScreen`）が持ち、トレーには `Binding` で渡す
- どのタブも、いちばん下に Plus の案内を添える（Plus でない人には試着できることを枠で囲んで、Plus の人には効いていること）。「アイコン」のタブでは、ホーム画面のアイコンについての文にする。
  「カード」のタブでは、ホームのカードについての文にする
- スライダー（暗幕・ぼかし・飾りの濃さ・量）は同じ部品（`AppearanceSlider`）。値は 5% ずつに丸め、百分率で出す。幅に収まれば 1 行（名前・スライダー・値）にして、トレーの行を低くする。
  収まらないとき（長い訳）は 2 行にして、両端の言葉をスライダーの左右に添える。アクセシビリティの大きな文字では、両端の言葉をスライダーの下に置く
- 文言は 12 言語（`Shared/Resources/Localizable.xcstrings`）

#### 全画面の試着

- 「全画面」で、映している見本を画面いっぱいに出す（`AppearanceTryOnScreen`。`fullScreenCover`）。ホームと予定の詳細は、実際の画面と同じく画面の大きさと文字の大きさのまま組む（縮めない）。
  シェアのカードは、書き出す大きさ（360pt 四方）より大きくせず、画面のまん中に出す
- 上に「閉じる」と「試着中」、下に見本の切り替えと、Plus でない人には「Plus で使う」を重ねる。「Plus で使う」は、全画面が閉じきってから課金画面を開く（重ねて出せないため）
- 見本を長押ししている間は、着せ替える前（標準の見た目。`AppearancePreview.rendering(settings:isComparing:)`）を出し、「試着中」を「着せ替える前」に替える。指を離すと試着に戻る
- 見本は押せない。その上に長押しを受ける透明な面を重ね、読み上げと UI テストにはこの面を見本として見せる（名前は映している見本、値は映しているもの。長押ししている間は「着せ替える前」）。
  読み上げでは、見本の操作「着せ替える前と比べる」で切り替える
- 映している見本は、着せ替えの画面と同じものを切り替える（全画面で替えた見本のまま戻る）

### シェアのカード

- Plus の人で背景の写真を ON にしていて写真があれば、予定の詳細から開くシェアのプレビューに `ShareCardStyle(theme: .shipping, background: .photo(fileName:))` を渡す（`ShareCardStyle.appearance(_:)`）。
  その予定の推しの背景の写真があればそれ、無ければ共通の写真（予定の詳細の地と同じ）。
  それ以外は `.shipping`。暗幕・ぼかしと飾りはカードに関わらない（[share-card.md](share-card.md) の「Plus の着せ替えで差し替える口」）

### 作らないもの

- 課金画面・シェアのカード・テーマの見本・ウィジェット・ライブアクティビティの地を写真や推しの写真の飾りにすること
- 新しいテーマや飾り、通信・解析・自前のサーバー、権限・プライバシーマニフェストの追加、外部ライブラリ

## コードの場所

| 役割 | 場所 |
| --- | --- |
| 設定（読み書き・前の版の強さの読み替え・推しごとの背景の写真）・暗幕とぼかし（幕の不透明度・ぼかしの半径・幕の色）・何を描くかの規則（Plus と設定と画面の推しから） | `OshiCon/Appearance/AppearanceSettings.swift`（`AppearanceSettings`・`AppearanceBackgroundStyle`・`AppearanceRendering`） |
| 背景の写真の上で、地の上の文字の後ろに敷く板（色と、敷くかの Environment `isOverAppearancePhoto`） | `OshiCon/Appearance/AppearanceTextPlate.swift`（`AppearanceTextPlate`・`appearanceTextPlate()`・`appearanceBlockPlate()`） |
| 設定と背景の写真のファイルを持つストア（共通・推しごとの差し替え・外す・メモリ上のストアの置き場所） | `OshiCon/Appearance/AppearanceStore.swift`（`AppearanceStore`。`OshiCon.swift` で environment に入れる） |
| 推しを削除したときに、その推しの背景の写真を消す | `OshiCon/Photo/OshiEditing.swift`（`OshiEditing.delete(oshiID:)`。`OshiEditorScreen` が `AppearanceStore` を渡す） |
| 背景の写真の置き方（覆う・中央に置いて左右を埋める・読む画素数・詳細で上を除く範囲） | `OshiCon/Appearance/AppearanceBackgroundLayout.swift` |
| 背景の写真を敷く View（読み込み・ぼかし・幕・左右の埋め）・上の端のグラデーション | `OshiCon/Appearance/AppearanceBackgroundPhoto.swift`（`AppearanceBackgroundPhotoView`・`AppearanceBackgroundPhotoLayers`・`AppearanceStatusBarFade`） |
| 飾りの形・並べ方・濃さ・量・出す推し、並べる推しの写真、並べ方（量ごとの大きさと間隔・ちらし方・どの枠にどの推し）・読む画素数 | `OshiCon/Appearance/OshiPhotoDecoration.swift`（`OshiPhotoDecorationShape`・`OshiPhotoDecorationArrangement`・`OshiPhotoDecorationStyle`・`OshiPhotoDecoration`・`OshiPhotoDecorationLayout`） |
| 飾りの写真を形の画像にする規則（切り抜き・缶バッジの輪とツヤ・チェキの枠とハート・影の余白） | `OshiCon/Appearance/OshiPhotoDecorationSprite.swift`（`OshiPhotoDecorationSprite`） |
| 飾りの View（形の画像の読み込みと、並べ方のとおりに置く） | `OshiCon/Appearance/OshiPhotoDecorationView.swift`（`OshiPhotoDecorationLayer`・`OshiPhotoDecorationSprites`・`OshiPhotoDecorationMarks`） |
| 十字とハートの並び（写真のある推しがいないときの飾り） | `Shared/Design/ThemeOrnaments+Gothic.swift`（`CrossesAndHeartsPattern`） |
| ホームの地 | `OshiCon/Appearance/AppearanceScreenBackground.swift`（`HomeScreen` と見本で使う） |
| 予定の詳細の地と、上の写真が溶け始める所 | `OshiCon/Appearance/AppearanceDetailBackground.swift`（`AppearanceDetailBackground`・`AppearanceDetailHeaderPosition`） |
| 試着の規則（見本の種類・大きさ・中身（選んでいる推しでの絞り込み）・見本ごとの推し・読み上げの名前と値・長押しの間の見た目・調整画面で読む画素数・百分率の文字） | `OshiCon/Appearance/AppearancePreview.swift` |
| 着せ替えの画面の並べ方（見本を上に置く・左に並べる）と、見本を見せる大きさ・シェアのカードをよける幅 | `OshiCon/Appearance/AppearancePreviewLayout.swift`（`AppearancePreviewLayout`） |
| UI テストから描いているものを読む口 | `OshiCon/Appearance/AppearanceUITestMarker.swift` |
| 着せ替えの画面（推しの帯・見本の舞台とトレーの並べ方・見本を押したときに開くタブ・バーの Plus の案内・全画面の試着を開く） | `OshiCon/Screens/Appearance/AppearanceSettingsScreen.swift` |
| 推しの帯 | `OshiCon/Screens/Appearance/AppearanceOshiBand.swift`（`AppearanceOshiBand`） |
| タブごとの決まり（並び・推しごとか全員共通か・効く画面・効かない見本の案内・点線で囲む所・使っているか）と、見本の所（押した所・開くタブ）・推しの帯の点 | `OshiCon/Screens/Appearance/AppearanceEditorTab.swift`（`AppearanceEditorTab`・`AppearanceEditorScope`・`AppearanceEditorEffect`・`AppearanceUnsupportedNotice`・`AppearancePreviewRegion`・`AppearanceSettings.hasOwnAppearance(for:)`） |
| タブの下の札と、全員共通のタブの注記 | `OshiCon/Screens/Appearance/AppearanceEditorEffects.swift`（`AppearanceEditorEffects`・`AppearanceSharedScopeNote`） |
| 見本の舞台（見本を横に送る並び・見本の下の切り替えと「全画面」） | `OshiCon/Screens/Appearance/AppearancePreviewStage.swift`（`AppearancePreviewStage`・`AppearancePreviewCarousel`・`AppearancePreviewControls`）・`AppearancePreviewSwitcher.swift` |
| 見本の上に重ねるもの（見本を押す面と読み上げ・点線と札・「試着中」の札・効かない見本の案内）と、見本の所の範囲を知らせる口 | `OshiCon/Screens/Appearance/AppearancePreviewOverlay.swift`（`AppearancePreviewOverlay`・`AppearancePreviewRegionKey`・`AppearanceTryOnTag`） |
| 見本（ホーム・予定の詳細・シェアのカード）と、iPhone の縦の画面に縮める枠 | `OshiCon/Screens/Appearance/AppearanceHomePreview.swift`・`AppearanceDetailPreview.swift`・`AppearanceSharePreview.swift`・`AppearancePhoneFrame.swift` |
| 設定のトレー（推しの帯（左右に並べるとき）・タブ・札・Plus の案内）と、「背景」「飾り」のタブの中身・スライダーの部品 | `OshiCon/Screens/Appearance/AppearanceEditorTray.swift`（`AppearanceEditorTray`）・`AppearanceBackgroundSettings.swift`・`AppearanceDecorationSettings.swift`・`AppearanceSlider.swift` |
| 全画面の試着 | `OshiCon/Screens/Appearance/AppearanceTryOnScreen.swift` |
| カードの見た目の設定（見た目・透け具合・一覧のカード）・推しの写真が無いときの戻し方・文字の読みやすさの規則（ガラスの黒・写真のグラデーション・一覧のカードの不透明度）・写真の敷き方 | `OshiCon/Appearance/AppearanceCardStyle.swift`（`AppearanceCardLook`・`AppearanceCardStyle`・`AppearanceCardContrast`・`AppearanceCardPhotoFraming`） |
| ホームのカードの描き方（Environment `appearanceCardStyle`・`appearanceCardBackdrop`・地を敷いて地の範囲を測る・カードの後ろに地を描き直してぼかす・ガラスの塗り・先頭のカードの地・推しの写真・外の線だけの縁取り・透かした一覧のカードの地） | `OshiCon/Screens/Home/HomeCardAppearance.swift`（`AppearanceCardBackdrop`・`appearanceHomeBackground(rendering:oshis:photos:ignoresSafeArea:)`・`AppearanceCardBackdropView`・`appearanceGlassTint(color:transparency:)`・`FeaturedCardGround`・`AppearanceCardOshiPhoto`・`appearanceCardBorder(_:isSingleLine:)`・`TranslucentListGround`）。使う側は `HomeComponents.swift`（`FeaturedEventCard`・`HomeEventRow`）・`HomeScreen.swift`（`HomeSection`） |
| 「カード」のタブの中身 | `OshiCon/Screens/Appearance/AppearanceCardSettings.swift`（`AppearanceCardSettings`） |
| アプリアイコンの名前の規則（色 ↔ 代替アイコンの名前・ホーム画面に出すアイコン・替えるか）と色（ライトとダーク） | `OshiCon/Appearance/AppIcon.swift`（`AppIconRule`・`AppIconRequest`・`AppIconPalette`） |
| ホーム画面のアイコンを合わせる係（システムの API とメモリ上の代わり・替える回数をまとめる・前面にある間だけ合わせる） | `OshiCon/Appearance/AppIconSynchronizer.swift`（`AppIconSynchronizer`・`AppIconSwitching`・`synchronizesAppIcon(_:plus:appearance:)`。`OshiCon.swift` で入れる） |
| 「アイコン」のタブの中身とアイコンの見本・UI テストの口 | `OshiCon/Screens/Appearance/AppearanceIconSettings.swift`（`AppearanceIconSettings`・`AppearanceIconPreview`・`AppIconPreviewMetrics`・`appIconUITestMarker(_:)`）・`AppIconImage.swift` |
| アイコンの Icon Composer のファイル | 主アイコン `OshiCon/AppIcon.icon`、代替アイコン `OshiCon/AlternateAppIcons/AppIcon-<色>.icon`（`scripts/make-alternate-app-icons.py` で作り直す） |
| 代替アイコンの名前のビルド設定 | `Configs/Project.xcconfig` の `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`（Xcode が Info.plist の `CFBundleAlternateIcons` を書く。Info.plist には手で書かない） |
| 設定の「着せ替え」の行 | `OshiCon/Screens/Settings/SettingsScreen.swift`（`PlusSettingsSection`） |
| 縦長の枠の調整と切り抜き | `OshiCon/Photo/`（[photo-crop.md](photo-crop.md)） |
| シェアのカードの地を選ぶ規則 | `OshiCon/Share/ShareCardStyle.swift`（`ShareCardStyle.appearance(_:)`） |

画面は `@Environment(AppearanceStore.self)` でストアを、`@Environment(\.isPlusUnlocked)` で Plus の状態を引き、`store.rendering(isPlusUnlocked:)` で描くものを決める。
背景の写真は必ず `store.photos` から読む（メモリ上のストアでは置き場所が `OshiPhotoLibrary.shared` と違う）。推しの写真は今までどおり `OshiPhotoLibrary.shared` から読む。
#Preview では `.environment(AppearanceStore.volatile(…))` を入れる。

## テスト

- Unit（Swift Testing）: `OshiConTests/Appearance/`
  - `AppearanceSettingsTests`: 設定の読み書き・不正な値（範囲の外の暗幕・ぼかし・濃さ・量・型の違う値・UUID でない id・知らない形と並べ方）・前の版の強さの読み替え、Plus と設定から決まる描くもの（暗幕とぼかし・飾りの形・並べ方・濃さ・量・出す推し、板と覆いを掛けるか）、
    飾りの濃さ・量を範囲に収めること・形と並べ方の既定と生の値と名前（`OshiPhotoDecorationStyleTests`）、暗幕とぼかし（`AppearanceBackgroundStyleTests`。範囲に収めること・前の版の弱・中・強とちょうど同じ値になること・位置を上げるほど濃く強いこと・暗幕とぼかしが別々に効くこと・ダークと飾りの分だけ幕が濃いこと・
    写真が見える薄さ（いちばん濃くて幕 0.6・ぼかし 10pt））、幕の色、板の上の本文と上の端のステータスバーの文字のコントラスト（出荷するテーマと 12 色で染めたテーマ、ライトとダークで 4.5:1 以上）
  - `AppearanceStoreTests`: 永続化（暗幕とぼかし・前の版の強さからの読み替え・飾りの形・並べ方・濃さ・量・出す推しと、もういない推しの分を外すこと）・取り込みの大きさ・差し替えと外すときの削除・読めない写真・Plus でないときも設定と写真が残ること・メモリ上のストア
  - `AppearanceBackgroundLayoutTests`: 縦向き・細長い地・iPad と横向き・余りが 1pt 未満・読む画素数・詳細で上を除く範囲・写真を読む前のコントラスト
  - `OshiPhotoDecorationTests`: 十字とハートの置き方、並べる推し（写真の無い推し・出さない推し・写真のある推しがいないとき・重なり・推し色・形と並べ方）、読む画素数
  - `OshiPhotoDecorationLayoutTests`: 量ごとの直径と間隔、量を増やすほど覆う割合が増えて量 100% で 9 割ほどになること、ならべるときはどの枠も同じ大きさで傾けないこと、どの量でも丸が重ならないこと、となり合う丸が別の推しになること
  - `OshiPhotoDecorationScatterTests`（ちらす）: 何度求めても同じこと・決まった値が変わっていないこと、画面の大きさや向きが変わっても同じ行と列の枠は同じこと、位置・大きさ・傾きの範囲とばらつき、
    上下左右の端の近くにも置くこと、iPhone・iPad の縦と横で地を 4 つに分けてどこも同じくらい覆うこと、量を増やすほど覆い、ならべるときと同じくらい覆うこと、となり合う枠が別の推しになること
  - `OshiPhotoDecorationSpriteTests`: 形ごとの画像の画素（丸・ハート・星の形の外が透明、缶バッジの推し色の輪とツヤ、チェキの白い枠と推し色のハート、影が下に落ちること）、影の余白と描く範囲、チェキの縦長、ハートと星が枠に収まること
  - `AppearancePreviewTests`: 試着は Plus によらず設定のとおり・実際の画面は Plus でなければ標準、長押しの間は着せ替える前（標準）、見本の種類（並び・切り替えの名前・読み上げの名前）、
    見本の中身と大きさ、予定の詳細とシェアのカードの見本に出す予定、読み上げの値（暗幕の濃さ・ぼかしの強さ・飾りの形・並べ方の名前と濃さ・量の百分率を含む。シェアのカードは背景の写真があるかだけ。全画面の試着の長押しの間は「着せ替える前」）
  - `AppearanceEditorTabTests`: タブの並び、推しごとか全員共通か、効く画面と効かない見本の案内が食い違わないこと、点線で囲む所、押した所と開くタブ（カードはステッカーより手前）、
    タブの点（背景は推しの写真が無ければ共通の写真、ステッカーは推しの置き方が無ければ共通の置き方で決める）、推しの帯の点（背景の写真とステッカーの置き方）
  - `AppearancePreviewLayoutTests`: 縦向きの iPhone（SE〜Pro Max）は見本を上に大きく置いて（画面の高さの 35% 前後）トレーに 240pt を残すこと（推しの帯の高さを除いても）、トレーを引き上げると見本を小さくすること、大きな文字では見本を小さくしてトレーに半分より多く残すこと、
    iPad と横向きの iPhone は左右に並べて見本と切り替えの行を高さに、左の列を幅の 4 割に収めること、iPad の狭い分割は上に置くこと、シェアのカードの見本の大きさと、となりの見本をよける幅、測れていない大きさ
  - `AppearanceUITestMarkerTests`: UI テストに見せる値
  - `AppearanceOshiBackgroundTests`: 推しごとの背景の写真の読み書き（不正な項目を読まない・無くなったらキーを消す）、描き分けの規則（推しの写真・共通に戻る・どちらも無い・背景 OFF・Plus でない・置き場所の外を指すファイル名・板と覆い・シェアのカードの地・UI テストの口）、
    ストア（取り込み・差し替えと外すときに前の写真だけを消す・読めない写真・Plus でないときも残す・推しの削除で消し、失敗したら消さない・メモリ上のストア）、試着（選んだ推しでの絞り込みと予定が無いときの見本の予定・見本ごとの推し・読み上げの値）、起動引数 `-sampleOshiBackground`
  - `AppIconTests`: 色と代替アイコンの名前（ピンクは主アイコン・名前から色）、Plus のときだけ選んだ色・使えなければ主アイコン、今と同じなら替えないこと、設定の読み書き（既定はピンク・知らない値はピンク）、
    ダークの色（ライトの地より暗く、ハートと 7:1 以上・ピンクは今のアイコンのまま）、アプリの Info.plist（iPhone と iPad）に 11 色の代替アイコンが入っていること、
    リポジトリの Icon Composer のファイルの色が `AppIconPalette` と同じで、図柄・影・透け方が主アイコンのままであること（`.icon` はアプリに入らないので、リポジトリから読む）。
    アイコンの見本の大きさ（`AppIconPreviewMetricsTests`）
  - `AppearanceCardStyleTests`: カードの見た目の読み書き（既定・知らない値・範囲の外の透け具合）、透け具合が効くとき、描くときの値（Plus でなければ推し色・カードだけでは板と覆いを足さない）、
    推しの写真が無いときに推し色に戻すこと、見た目の名前、写真の敷き方、ストア（永続化・ほかの設定を変えない）
  - `OshiConTests/Design/AppearanceCardContrastTests`: ガラス（12 色 × 透け具合 0〜100% を 5% 刻み。後ろが白・黒・灰色・原色・各チャンネル 5 段の 125 色・テーマの地）・推しの写真（グラデーションのどこでも）・札・
    一覧のカード（出荷するテーマと 12 色で染めたテーマ × ライトとダーク × 透け具合）の文字が 4.5:1 以上、ガラスの地がどのチャンネルも推し色の塗りより明るくならないこと、下限がいちばん薄い濃さであること、透けるほど後ろが映ること、
    透け具合 0% で推し色のまま・100% で後ろが黒なら推し色の塗りの 2 割の明るさを残すこと、ぼかしの強さ、地が文字の明るさをまたぐときは通さないこと
  - `AppIconSynchronizerTests`: 同じアイコンには替えない、解約で主アイコンに戻して Plus に戻ったら選んだ色に戻す、Plus でなければ替えない、替えている間に続けて選んだら終わってから最後の色に 1 回だけ替える、
    替えられなかった色は選び直すまで替え直さない、代替アイコンを使えない端末では替えない、メモリ上のストアではシステムの API を呼ばない
  - ほかに `OshiConTests/Photo/OshiEditingTests`（推しの写真の差し替え・削除で背景の写真が消えない）、`PhotoCropRectangleTests`・`PhotoResizerRectangleCropTests`（縦長の枠）、
    `OshiConTests/Share/ShareCardAppearanceStyleTests`（シェアのカードの地を選ぶ規則）
- UI（XCTest）: `OshiConUITests/AppearanceUITests`・`AppearanceTryOnUITests`（起動と操作は親の `AppearanceUITestCase`）。起動引数 `-useInMemoryStore -useTestPhoto` と日本語で起動する
  - `AppearanceUITests`
    - `-plusLocked`: 設定の「着せ替え」の行（`settings.appearance`）→ 「背景」のタブ（`appearance.tab.background`）で写真を選ぶ（`appearance.selectPhoto`。`-useTestPhoto` で生成した画像）→ 縦長の調整（`photoCrop.done`）→
      見本（`appearance.preview` の読み上げの値）に映る → 暗幕とぼかしのスライダー（`appearance.backgroundScrim`・`appearance.backgroundBlur`。背景が OFF なら押せない）・背景の ON/OFF（`appearance.backgroundToggle`）・
      「飾り」のタブ（`appearance.tab.decoration`）の飾りの ON/OFF（`appearance.decorationToggle`）・写真を変える・外す（`appearance.removePhoto`）→ バーの「Plus で使う」から課金画面を開く（`appearance.openPaywall`）。ホームと詳細は標準のまま。
      見本の読み上げの値には「試着中」を添える
    - `-plusUnlocked`: 使えていることを示し（`appearance.plusActive`）、全画面の試着に「Plus で使う」を出さず、ホームと詳細に写真と飾りが効く。背景を OFF にすると飾りだけになる
    - `-plusUnlocked -seedSampleData`: 飾りが OFF のときはスライダーを押せない → 飾りを ON にして、濃さ・量のスライダー（`appearance.decorationOpacity`・`appearance.decorationAmount`）を右へ動かすと、動いた後の値が見本に映る（CI の Simulator ではちょうど端まで届かないことがあるので、端の値は求めず、狙った向きに動いたことと見本の値がスライダーの値と同じことを確かめる） →
      見本の推しの切り替え（`appearance.decorationOshi.<並びの番号>`。スイッチとして見える）で外せる → ホームに飾りが効く。
      スライダーと推しの切り替えを動かすときも、見本が画面の中にあって設定と重ならないことを確かめる
    - `-plusUnlocked -seedSampleData`: 見本の先頭のカードを押すと「カード」のタブ、地を押すと「背景」のタブが開く。タブの下の札（`appearance.effects`）の値が、そのタブの効く画面とどの推しの分か
    - `-simulateAppStoreDistribution`: App Store 版でも「着せ替え」の行が出る
  - `AppearanceIconUITests`
    - `-plusLocked`: 「アイコン」のタブ（`appearance.tab.icon`）で、上の見本がアイコンの見本（`appearance.icon.preview`。値は色の名前）に替わる → 色（`appearance.icon.<OshiColor の生の値>`）を押すと見本に映るが、
      ホーム画面のアイコンは `pink` のまま（札は「ホーム画面、全員共通」）→ ほかのタブに戻ると、ホーム・予定の詳細・シェアの見本に戻り、選んだ色は残る
    - `-plusUnlocked`: 色を選ぶとホーム画面のアイコンも替わり、ピンクで戻る
    - メモリ上のストアではシステムの API を呼ばない（`InMemoryAppIconSwitcher`）ので、ホーム画面に出ているアイコンの色は「アイコン」のタブに置く 1pt の口（`appearance.icon.homeScreen`。`OshiColor` の生の値）で確かめる
  - `AppearanceCardUITests`
    - `-plusUnlocked -seedSampleData`: 予定の詳細の見本で「カード」のタブ（`appearance.tab.card`）を開くと、見本の上に案内（`appearance.preview.notice`）が出て、「ホームで見る」（`appearance.preview.showHome`）でホームの見本になる → 推し色のときは透け具合（`appearance.cardTransparency`）を押せない →
      ガラス（`appearance.cardLook.glass`）にすると見本に映り、透け具合を動かせる → 「一覧のカードも透かす」（`appearance.cardListToggle`）→ ホームに効き（`home.appearance` が `cardGlass,listGlass`）、
      予定の詳細は `standard` のまま → 推しの写真（`appearance.cardLook.oshiPhoto`）にして一覧のカードを戻すと透け具合を押せなくなり、ホームは `cardPhoto`
    - `-plusLocked -seedSampleData`: 見た目を選ぶと見本に映るが、ホームは `standard` のまま
  - `AppearanceTryOnUITests`（`-plusLocked -seedSampleData`）
    - 見本の切り替え: 下の切り替え（`appearance.previewKind.home`・`.eventDetail`・`.share`）と見本の外側の横のスワイプ（`swipeOutsidePreview`。見本の左右の余白のまん中から）で見本が替わり（見本の読み上げの名前）、切り替えの選択も付いてくる。
      見本の上の横のスワイプでは替わらず、着せ替えの画面から戻らない。選んだ写真が、シェアのカードの見本にも予定の詳細の見本にも映る
    - 全画面の試着: 「全画面」（`appearance.fullScreen`）で、映していた見本のまま全画面（`appearance.tryOn.preview`）を出す → 全画面でも切り替えられる
      （`appearance.tryOn.previewKind.*`。全画面の下に着せ替えの画面の要素が残るので、切り替えの identifier を分けている） → 長押しして離すと試着に戻る →
      閉じる（`appearance.tryOn.close`）と、全画面で替えた見本のまま戻る → 全画面の「Plus で使う」（`appearance.tryOn.openPaywall`）は、全画面を閉じてから課金画面を開く。
      長押ししている間の見た目（着せ替える前）は、UI テストでは読めないので Unit テストで確かめる
  - 見本は設定のトレーの外にあるので、設定を探して送るときはトレーの設定（`appearance.form`）の上で指を動かす（見本の上では送れない）
  - 着せ替えの画面ではタブバーを隠すので、ほかのタブへは設定に戻ってから移る
  - `AppearanceDecorationShapeUITests`（#353）
    - `-plusUnlocked -seedSampleData`: 飾りが OFF のときは形（`appearance.decorationShape.<形の生の値>`）と並べ方（`appearance.decorationArrangement.<並べ方の生の値>`）を押せず、既定は丸・ならべるが選択中 →
      飾りを ON にして形と並べ方を選ぶと、選んだものだけが選択中になり、見本（`飾りの形 ハート`・`飾りの並べ方 ちらす`）と全画面の試着に映る（設定を変えている間も見本は画面の中にある）→
      ホームと予定の詳細の地の口が `decoration:cheki:scatter`
    - `-plusLocked -seedSampleData`: 形と並べ方を選ぶと見本に映るが、ホームは `standard` のまま
  - スクリーンショット（PR・App Store）は、見本の着せ替え `-sampleAppearance` に `-sampleDecorationShape <形の生の値>`・`-sampleDecorationArrangement <並べ方の生の値>` を足すと、その形と並べ方で起動する
    （`LaunchOptions.sampleDecorationShape`・`sampleDecorationArrangement`。読み方は `SampleDataScreenshotTests`）
  - `AppearanceOshiBackgroundUITests`（`-plusUnlocked -seedSampleData`）: 推しの帯の「すべて」（`appearance.oshi.common`）で共通の写真を選ぶと「すべて」に点が付く（値が「共通の着せ替えあり」）→
    推し（`appearance.oshi.<並びの番号>`）を選ぶと見本が共通の写真のまま、写真の行（`appearance.backgroundPhoto`）がその推しの名前、札が「ミナトの分」→
    その推しの写真を選ぶと見本（ホーム・予定の詳細）が「推しの背景の写真あり」、帯のその推しに点が付く →「飾り」のタブは札が「全員共通」で、推しを選んでいても全員に効くことの注記が出る →
    「すべて」に戻すと共通の写真 → ホームで、すべては `photo`、その推しで絞り込むと `oshiPhoto`、ほかの推しは `photo` →
    その推しの予定の詳細は `oshiPhoto`、ほかの推しの予定の詳細は `photo`
  - ホームと詳細の地は読み上げから外しているので、メモリ上のストアのときだけ 1pt の透明な要素（`home.appearance`・`eventDetail.appearance`。`AppearanceUITestMarker`）を置き、
    そのラベル（`standard`・背景の写真（共通は `photo`、推しごとは `oshiPhoto`）・飾り（`decoration:<形>:<並べ方>`。例 `decoration:heart:scatter`）と、ホームだけはカードの見た目（`cardGlass`・`cardPhoto`）と `listGlass` を `,` でつないだもの）で描いているものを確かめる
    （暗幕とぼかしの値・透け具合は見本の読み上げの値で確かめる）。端末のストアで動くアプリには置かない
  - スクリーンショット用に、起動引数 `-sampleCardLook <AppearanceCardLook の生の値>`・`-sampleTranslucentList` でカードの見た目を入れておける（メモリ上のストアのときだけ）
  - メモリ上のストアでは、着せ替えの設定は別の UserDefaults（`jp.shilokuma.OshiCon.InMemoryAppearance`）、写真は一時ディレクトリに置き、起動のたびに空にする。
    そのため 1 回の起動の中で写真を選んでから確かめる
- iPad Pro 13-inch (M5) でビルドし、横向き・大きな文字・ダークは #Preview（着せ替えの画面・見本の舞台・見本・切り替え・トレー・全画面の試着・背景の写真・飾り・詳細の地）で見る

## 実機で確かめること

- **大きな写真の取り込み**: 4800 万画素（ProRAW・HEIF）の写真を背景に選んで、調整画面が開くまでと「完了」から見本に映るまでの速さ、メモリ（推しの写真の #135 と同じ観点。背景は上限が 2560px で、狭く切り抜くと元の大きさで読む）
- **ぼかしの重さ**: ホームと予定の詳細のスクロール、iPad と横向きの左右の強いぼかし（60pt）、回転・Split View で大きさが変わったときに、引っかかり・発熱が無いか。古い端末（iOS 17 の最も古い対応端末）でも見る
- 暗幕とぼかしの見え方（既定の暗幕 50%・ぼかし 40% で推しの写真がはっきり見えるか、スライダーの範囲が足りるか。飾りの ON/OFF で幕の濃さが変わるのが不自然でないか）、ダークの外観、ダイナミックタイプの大きな文字で崩れないか
- **ぼかしの重さ（スライダー）**: ぼかしのスライダーを動かしている間、見本（ホームと予定の詳細を同時に描く）の追従に引っかかりが無いか
- **飾りの描画の重さ**: 量 100%・濃さ 100% で、iPad（横向き・Split View）のホームと予定の詳細のスクロール、着せ替えの画面でスライダーを動かしたときの見本の追従に、引っかかりが無いか。
  形（特に影のある缶バッジ・チェキ）と並べ方（ちらす）を切り替えたときの見本の追従と、ホームのスクロールでも見る（#353）
- **飾りの形と並べ方**（#353）: 5 つの形とちらすの見え方（既定の濃さ 40% で形が分かるか、ちらしたときに偏って見えないか・重なりが気にならないか、缶バッジの推し色の輪とチェキの白い枠が明るい写真・暗い写真の上で浮かないか）。
  ダークの外観で缶バッジの輪の色が替わるか。形の選択の絵が大きな文字で崩れないか
- **着せ替えの画面の見本**: いちばん小さい iPhone（SE・17e）で、上の見本が大きすぎて設定のトレーが狭くないか、設定を操作しやすいか（大きな文字を含む）。
  iPad の Split View・Stage Manager で窓の大きさを変えたとき・回転したときに、並べ方が切り替わっても崩れず、映している見本がまん中に止まったままか
- **見本を横に送る操作**: 見本の外側の横のスワイプで 1 枚ずつ送れるか（シェアのカードを映しているときは外側が狭い）。見本の上の横のスワイプで送らず、iOS 26 の「画面のどこからでも戻れるスワイプ」と紛れないか
  （見本の外側でいちばん左のホームの見本を右へ払うと、設定に戻る）
- **見本を押す操作**（1.5.0。#387）: 先頭のカード・地を押すと、そのタブが開くか。押したつもりが無いのに替わらないか（スクロールの途中など）。VoiceOver で見本の操作「背景を変える」「カードを変える」が使えるか
- **全画面の試着**: 長押しで着せ替える前に替わり、指を離すと戻るか。VoiceOver で、見本の操作「着せ替える前と比べる」で切り替えられるか。横向き・iPad で崩れないか
- 飾りの見え方（既定の濃さ 40%・量 25% が好みに合うか、埋め尽くしたときに推しの顔が分かるか、推しが 2 人のときに上下の行で同じ推しが並ぶのが気にならないか）
- 幕を薄くしたので、明るい写真・暗い写真の上で、iOS 17・18 の透けたバー（ナビゲーションバーの ＋・いちばん下までスクロールしたときのタブバー）が読めるか。上の端のグラデーションが不自然でないか（iPad・横向きを含む）。見出しのリボンの札と案内の板が大きな文字で崩れないか
- 購入・解約・期限切れ（Xcode の StoreKit の Manage Transactions）で、ホームと詳細がその場で切り替わり、写真と設定が残ること（推しごとの写真も）
- **推しごとの背景**: ホームで絞り込みを続けて切り替えたときに、写真の切り替わりが引っかからないか・前の写真が残って見えるのが不自然でないか（大きな写真・古い端末）。
  推しを削除した後に、その推しの写真が端末に残っていないか（App Group のコンテナ）
- VoiceOver で、ホームと詳細の読み上げ・並びが変わらないこと
- **カードの見た目**（#348）
  - ガラスと透かした一覧のカードのぼかし（カードごとに地を描き直してぼかす）で、ホームのスクロール・着せ替えの画面で透け具合のスライダーを動かしたときに、引っかかり・発熱・メモリの増え方が無いか（古い端末・iPad を含む）。
    スクロール・回転・iPad の分割で、カードの中の地が外の地とずれないか
  - ガラスの透け具合を上げたときの見え方（後ろの写真の色と形が見えるか・推し色が残るか・暗い写真の上で暗くなりすぎないか）、推しの写真の見え方（グラデーションで顔が暗くなりすぎないか・22% の位置で顔が切れないか）、ライトとダーク
  - 透かした一覧のカードの残り日数の札が、大きな文字・iPad で崩れないか
- **アプリアイコン**（#336）
  - Plus で色を選んだとき、システムの知らせ（「"推し活カウント"のアイコンを変更しました」）が 1 回だけ出て、ホーム画面・App スイッチャー・Spotlight・設定のアイコンが替わるか。色を続けて押したときに知らせが重ならないか
  - ダーク・ティント・クリアの外観（iOS 26 のホーム画面のカスタマイズ）で、12 色のアイコンが今のピンクのアイコンと同じように見えるか。iOS 17・18（平らな画像）でも見る
  - 購入・解約・期限切れ（Xcode の StoreKit の Manage Transactions）で、ピンクに戻る・選んだ色に戻るのがそれぞれ 1 回だけで、起動のたびや前面に来るたびに知らせが出ないか
  - 課金画面で買った直後にアイコンが替わり、知らせが課金画面の上に出ても操作に困らないか
  - iPad（横向き・Split View）でも替わるか

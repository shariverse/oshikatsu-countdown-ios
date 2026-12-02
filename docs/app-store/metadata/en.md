# App Store の掲載文（en：英語・既定の言語）

文字数の上限は App Store Connect の制限（アプリ名 30 文字、サブタイトル 30 文字、プロモーションテキスト 170 文字、キーワード 100 文字、説明文 4,000 文字）。
見出しはスクリプトが探すので日本語のまま変えない。各見出しの下の最初のコードブロックが登録される文面。

言葉の選び方: アニメ・アイドルのファンの間で通じる "oshi" をそのまま使い、初出で "fave"・"bias"（K-POP の言い方）を添えた。
推し色は "member color"、予定は "event"。
英語圏で "oshi" はほとんど検索されない（K-POP のファンは "bias"）ので、アプリ名は先頭の "Oshi Countdown" だけを残し、検索の語（Kpop・idol・concert・bias・birthday・widget）はアプリ名の後ろ・サブタイトル・キーワードで取る（#413）。

## アプリ名（30 文字まで）

```
Oshi Countdown: Kpop & Idol
```

（27 文字）

#413 で後ろを "Fan Event Days" から "Kpop & Idol" に替えた。"fan event" はほとんど検索されず、"event countdown"・"days until" は評価が数千〜20 万件の汎用のアプリが占める。
一方で "kpop countdown" は米国・英国の上位 10 件にカウントダウンのアプリが無く、"kpop widget"・"idol countdown" は評価の少ないアプリ（0〜57 件）が上位にいる（2026-12 に iTunes Search API で確かめた）。
"oshi countdown" の検索では 1 位に出るが、"oshi" だけでは米国・英国とも 50 位以内に出ない。
ハイフンは空白として扱われるとされる（AppTweak）ので、"kpop" の検索に当たるよう名前は "Kpop" と書いた。

## サブタイトル（30 文字まで）

```
Concert & bias birthday widget
```

（30 文字）

#413 で "K-pop" を名前に移し、K-POP のファンの言い方の "bias birthday" と "widget" を入れた。"concert"・"birthday" は残した。

## プロモーションテキスト（170 文字まで）

```
New look for Home, event details and the oshi list, free. Plus (paid) adds a background for each oshi and 12 app icon colors. Try it all on first. Free stays free.
```

（163 文字）

1.4.0 の告知（推し活らしい見た目と、Plus の着せ替えの拡充）。検索には効かないので、キーワードは並べない。価格の数字は書かない。

## 説明文（4,000 文字まで）

```
For K-pop, idol, anime and VTuber fans: count down the days to your oshi's concerts, birthdays, release days and streams. On the big day, a Live Activity on your Lock Screen and in the Dynamic Island counts down to showtime, for free.

◆ Countdown to showtime on the big day
For events with a start time, the Live Activity starts 3 hours before, so you can check the time left without opening the app.

◆ Countdowns in your oshi's color
Add your oshi (your fave, your bias) with their name and member color, and their events and countdowns appear in that color. Use a photo of your oshi as their avatar, and put your oshi in any order: the app and widgets take on the color of the oshi at the top. On the Oshi tab, your top oshi gets a big "Top oshi!" card, with each oshi's next event and days left.

◆ Your next event, down to the second
The nearest event is shown large at the top of Home as a ticket, with your oshi's photo as a cheki-style instant photo. Open an event to see "N days left" with hour, minute and second tiles ticking down, and a heart that shows how far you've come. Pin your most important event and filter by oshi.

◆ Events that repeat every year
Set birthdays and anniversaries to repeat every year, and the app counts down to the same date next year. Events on February 29 are counted on February 28 in non-leap years.

◆ Home Screen and Lock Screen widgets
• Countdown: days left until one event you choose (also on the Lock Screen)
• Oshi Count: your upcoming events, nearest first

◆ Reminders before your events
Get notified 30 days, 7 days and 1 day before, on the day, and 1 hour before the start time. Change the timings and the time of day in Settings.

◆ Share your countdown as an image
Turn "N days left" into a square card with your oshi's photo and member color, and share it anywhere. The image is created on your device.

◆ Oshi Countdown Plus (paid)
• Oshi Photo widget: your oshi's photo behind the days left
• Custom Look: dress up Home and event details with your oshi's photos as the background and decorations, with a different background for each oshi if you like
• Decoration shapes and layouts: circles, hearts, stars, can badges or instant photos, in a grid or scattered
• Card looks: member color, glass or your oshi's photo for the top card on Home
• App icon: choose your Home Screen icon from the 12 member colors
Try it all on with big previews and on full screen before you use it, even without Plus.
Choose a monthly or yearly subscription (yearly includes a 1-week free trial) or a one-time purchase, which also covers Plus features added later.
Everything that's free today, including countdowns, widgets, reminders, Live Activities and sharing, stays free. We won't move it behind Plus.

◆ iPhone and iPad, no ads, data on your device
Works on iPhone and iPad, with Dark Mode. No ads and no account. Your oshi, photos and events are stored only on your device and are never sent anywhere.
(They're included in device backups to iCloud or a computer, and erased when you delete the app.)

About subscriptions
• Payment is charged to your Apple Account at confirmation of purchase. Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period, and renewal is charged within the 24 hours before it ends.
• The free trial turns into a paid yearly subscription unless canceled at least 24 hours before it ends.
• Manage or cancel in Settings > [your name] > Subscriptions.
• After a subscription ends, the app returns to the standard look and keeps the photos you chose.

Terms of Use (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://shilokuma.jp/privacy/oshikatsu-countdown/
```

（3724 文字）

冒頭の 1〜2 文は「more」を押さなくても読めるので、競合に無い「当日は開演まで Dynamic Island とロック画面で秒読み（無料）」を入れた。
Plus は審査ガイドライン 2.3.2・3.1.2 に合わせ、自動更新・お試しのあとの課金・解約の方法を書いた。価格の数字は書かない。

1.4.0 の新しいことは、ほかの言語と同じく「Your next event」「Countdowns in your oshi's color」の段落と Plus の行に足した。Plus の行のうち「Decoration shapes and layouts」「Card looks」は 1.4.0 に入った（#357・#356）。選択肢の名前はアプリの訳（Grid・Scatter・Glass など）にそろえた。
説明文は検索には効かないが、米国のストアの App Store のタグ（App tags）は `en-US` のメタデータから付くので、K-POP・ウィジェット・ライブアクティビティの語を自然な文で入れている。
#413 で、冒頭に誰のためのアプリか（K-pop, idol, anime and VTuber fans）を足した。英語圏では "oshi" が通じないので、最初の 1 文で分かるようにした。

## キーワード（100 文字まで・カンマ区切り）

アプリ名・サブタイトルの語（oshi, countdown, kpop, idol, concert, bias, birthday, widget）は外した。

en-US の掲載が検索に効くのは米国と日本だけ（ほかのほとんどの国は en-GB。[README.md](../README.md) の「検索の語」）。
日本のストアでは ja と en-US が効くので、日本のファンが英字で打つ語（vtuber・jpop・dday）もここに入れ、ja のキーワードからは英字の語を外した。
米国では zh-Hans・zh-Hant・fr・ko・pt-BR・es-MX の掲載も効く。言語をまたいで語は組み合わさらないとされる（AppTweak・MobileAction）ので、"days until"・"days left"・"fan meeting" のような組み合わせは同じ欄に入れた。
#413 で外した語: photo（汎用の語）、live・stream・otaku（それぞれの国の欄と en-GB に回した）。

```
comeback,stan,fandom,vtuber,anniversary,release,tour,fan,meeting,days,until,left,jpop,bday,dday
```

（95 文字）

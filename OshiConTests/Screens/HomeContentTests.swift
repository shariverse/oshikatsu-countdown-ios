//
//  HomeContentTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

struct HomeContentTests {
    private let minato = Oshi(name: "ミナト", color: .navy)
    private let lumina = Oshi(name: "ルミナ", color: .pink)
    private let today = DomainFixtures.day(2026, 10, 18)

    private func event(
        _ title: String,
        oshi: Oshi?,
        day: CalendarDay,
        repeatsYearly: Bool = false,
        isPinned: Bool = false
    ) -> OshiEvent {
        OshiEvent(
            oshiID: oshi?.id,
            kind: .live,
            title: title,
            day: day,
            repeatsYearly: repeatsYearly,
            isPinned: isPinned,
            createdAt: DomainFixtures.date(2026, 9, 1)
        )
    }

    private var events: [OshiEvent] {
        [
            event("ミナトのライブ", oshi: minato, day: DomainFixtures.day(2026, 10, 25)),
            event("ルミナのライブ", oshi: lumina, day: DomainFixtures.day(2026, 10, 20), isPinned: true),
            event("推しなしの予定", oshi: nil, day: DomainFixtures.day(2026, 11, 1)),
            event("終わったライブ", oshi: minato, day: DomainFixtures.day(2026, 10, 1))
        ]
    }

    @Test("すべてのときは、ピン留めを先頭に、これからの予定を近い順に出す。終わった予定は設定で出す")
    func allEvents() {
        let hidden = HomeContent(
            events: events,
            oshis: [minato, lumina],
            selectedOshiID: nil,
            showsPastEvents: false,
            today: today,
            locale: DomainFixtures.japanese
        )
        #expect(hidden.featured?.event.title == "ルミナのライブ")
        #expect(hidden.upcoming.map(\.event.title) == ["ルミナのライブ", "ミナトのライブ", "推しなしの予定"])
        #expect(hidden.past.isEmpty)
        #expect(hidden.emptyState == nil)

        let shown = HomeContent(
            events: events,
            oshis: [minato, lumina],
            selectedOshiID: nil,
            showsPastEvents: true,
            today: today,
            locale: DomainFixtures.japanese
        )
        #expect(shown.past.map(\.event.title) == ["終わったライブ"])
    }

    @Test("推しで絞り込むと、その推しの予定だけ。先頭はその中で選ぶ")
    func filterByOshi() {
        let content = HomeContent(
            events: events,
            oshis: [minato, lumina],
            selectedOshiID: minato.id,
            showsPastEvents: true,
            today: today,
            locale: DomainFixtures.japanese
        )
        #expect(content.selectedOshiID == minato.id)
        #expect(content.featured?.event.title == "ミナトのライブ")
        #expect(content.upcoming.map(\.event.title) == ["ミナトのライブ"])
        #expect(content.past.map(\.event.title) == ["終わったライブ"])
    }

    @Test("選んでいた推しが消えたら「すべて」に戻す")
    func removedOshiFallsBackToAll() {
        let content = HomeContent(
            events: events,
            oshis: [lumina],
            selectedOshiID: minato.id,
            showsPastEvents: false,
            today: today,
            locale: DomainFixtures.japanese
        )
        #expect(content.selectedOshiID == nil)
        #expect(content.upcoming.count == 3)
    }

    @Test("画面が持つ絞り込みの選択も、選んでいた推しが消えたら「すべて」に戻し、残っていればそのままにする")
    func validSelection() {
        #expect(HomeContent.validSelection(minato.id, among: [lumina.id, minato.id]) == minato.id)
        #expect(HomeContent.validSelection(minato.id, among: [lumina.id]) == nil)
        #expect(HomeContent.validSelection(minato.id, among: []) == nil)
        #expect(HomeContent.validSelection(nil, among: [lumina.id]) == nil)
    }

    @Test("予定が 1 件も無いとき・絞り込んだ推しの予定が無いときの案内")
    func emptyStates() {
        #expect(HomeContent(
            events: [], oshis: [], selectedOshiID: nil, showsPastEvents: false, today: today, locale: DomainFixtures.japanese
        ).emptyState == .noEvents)
        let others = [event("ルミナのライブ", oshi: lumina, day: DomainFixtures.day(2026, 10, 20))]
        let filtered = HomeContent(
            events: others,
            oshis: [minato, lumina],
            selectedOshiID: minato.id,
            showsPastEvents: false,
            today: today,
            locale: DomainFixtures.japanese
        )
        #expect(filtered.emptyState == .noEventsForOshi)
        #expect(filtered.featured == nil)
    }

    @Test("終わった予定しか無いときは案内を出さず、これからの予定は空")
    func onlyPastEvents() {
        let past = [event("終わったライブ", oshi: minato, day: DomainFixtures.day(2026, 10, 1))]
        let content = HomeContent(
            events: past, oshis: [minato], selectedOshiID: nil, showsPastEvents: false, today: today, locale: DomainFixtures.japanese
        )
        #expect(content.emptyState == nil)
        #expect(content.featured == nil)
        #expect(content.upcoming.isEmpty)
    }

    private func itemsForTexts(locale: Locale) -> [HomeContent.Item] {
        HomeContent(
            events: [
                event("ライブ", oshi: minato, day: DomainFixtures.day(2026, 10, 25)),
                event("誕生日", oshi: minato, day: DomainFixtures.day(2000, 10, 18), repeatsYearly: true),
                event("推しなし", oshi: nil, day: DomainFixtures.day(2026, 11, 1))
            ],
            oshis: [minato],
            selectedOshiID: nil,
            showsPastEvents: false,
            today: today,
            locale: locale
        ).upcoming
    }

    @Test("行の補足は日付と推しの名前。毎年くり返す予定は「毎年」、推しなしは「推しなし」。色は推し色か無彩色")
    func itemTexts() {
        let items = itemsForTexts(locale: DomainFixtures.japanese)
        #expect(items.map(\.supportingText) == ["10月18日(日) · 毎年", "10月25日(日) · ミナト", "11月1日(日) · 推しなし"])
        #expect(items.map(\.countdownText) == ["今日！", "あと 7 日", "あと 14 日"])
        #expect(items.map(\.color) == [.navy, .navy, .black])
        #expect(items.map(\.accessibilityLabel) == [
            "誕生日、10月18日 日曜日、毎年、今日！",
            "ライブ、10月25日 日曜日、ミナト、あと 7 日",
            "推しなし、11月1日 日曜日、推しなし、あと 14 日"
        ])
        // 先頭のカードは、札（見出しと予定の種類）・推しの名前・タイトル・残り日数・日付の順に読む
        #expect(items[1].featuredAccessibilityLabel == "いちばん近い予定、ライブ、ミナト、ライブ、あと 7 日、10月25日 日曜日")
    }

    @Test("先頭のカードの読み上げは、半券の開始の時刻と会場まで読む。推しなし・会場なしの予定は、その分を読まない")
    func featuredAccessibilityLabel() {
        let dome = OshiEvent(
            oshiID: minato.id,
            kind: .live,
            title: "5th LIVE",
            day: DomainFixtures.day(2026, 10, 25),
            startTime: TimeOfDay(hour: 17, minute: 0),
            venue: "東京ドーム",
            isPinned: true,
            createdAt: DomainFixtures.date(2026, 9, 1)
        )
        let release = OshiEvent(
            oshiID: nil,
            kind: .release,
            title: "アルバム",
            day: DomainFixtures.day(2026, 10, 18),
            createdAt: DomainFixtures.date(2026, 9, 1)
        )
        let featured = { (events: [OshiEvent]) in
            HomeContent(
                events: events, oshis: [minato], selectedOshiID: nil, showsPastEvents: false, today: today, locale: DomainFixtures.japanese
            ).featured
        }
        #expect(featured([dome, release])?.featuredAccessibilityLabel == "ピン留め、ライブ、ミナト、5th LIVE、あと 7 日、10月25日 日曜日、開演 17:00、東京ドーム")
        #expect(featured([release])?.featuredAccessibilityLabel == "いちばん近い予定、発売日、アルバム、今日！、10月18日 日曜日")
    }

    @Test("英語では日付・残り日数・読み上げの区切りも英語の書き方になる")
    func itemTextsInEnglish() {
        let items = itemsForTexts(locale: DomainFixtures.english)
        #expect(items.map(\.supportingText) == ["Sun, Oct 18 · Every year", "Sun, Oct 25 · ミナト", "Sun, Nov 1 · No oshi"])
        #expect(items.map(\.countdownText) == ["Today!", "7 days left", "14 days left"])
        #expect(items[1].accessibilityLabel == "ライブ, Sunday, October 25, ミナト, 7 days left")
        #expect(items[1].featuredAccessibilityLabel == "Up Next, Live, ミナト, ライブ, 7 days left, Sunday, October 25")
    }

    @Test("推しが見つからない予定は推しなしとして出す")
    func missingOshi() {
        let orphan = event("消えた推しの予定", oshi: Oshi(name: "消えた"), day: DomainFixtures.day(2026, 10, 25))
        let item = HomeContent(
            events: [orphan], oshis: [minato], selectedOshiID: nil, showsPastEvents: false, today: today, locale: DomainFixtures.japanese
        ).upcoming[0]
        #expect(item.oshi == nil)
        #expect(item.supportingText == "10月25日(日) · 推しなし")
    }
}

/// ホームのラベルの絞り込み。
struct HomeContentLabelTests {
    private let stage = OshiLabel(name: "舞台")
    private let stream = OshiLabel(name: "配信")
    private let unused = OshiLabel(name: "誰もいない")
    private let today = DomainFixtures.day(2026, 12, 1)
    private let minato: Oshi
    private let ren: Oshi
    private let lumina = Oshi(name: "LUMINA", color: .pink)

    init() {
        minato = Oshi(name: "ミナト", color: .navy, labelIDs: [stage.id])
        ren = Oshi(name: "レン", color: .purple, labelIDs: [stage.id, stream.id])
    }

    private var oshis: [Oshi] {
        [lumina, minato, ren]
    }

    private func event(_ title: String, oshi: Oshi?, days: Int, isPinned: Bool = false) -> OshiEvent {
        OshiEvent(
            oshiID: oshi?.id,
            kind: .live,
            title: title,
            day: today.adding(days: days),
            isPinned: isPinned,
            createdAt: DomainFixtures.date(2026, 11, 1)
        )
    }

    private var events: [OshiEvent] {
        [
            event("ドーム", oshi: lumina, days: 12, isPinned: true),
            event("ミナトの誕生日", oshi: minato, days: 3),
            event("大千秋楽", oshi: ren, days: 18),
            event("遠征の宿", oshi: nil, days: 6)
        ]
    }

    private func content(
        _ filter: OshiEventFilter,
        events: [OshiEvent]? = nil,
        oshis: [Oshi]? = nil,
        locale: Locale = DomainFixtures.japanese
    ) -> HomeContent {
        HomeContent(
            events: events ?? self.events,
            oshis: oshis ?? self.oshis,
            labels: [stage, stream, unused],
            filter: filter,
            showsPastEvents: false,
            today: today,
            locale: locale
        )
    }

    @Test("絞り込みに出すラベルは、推しが付いたものだけ。並びはラベルの並びのまま")
    func filterLabels() {
        #expect(content(.all).labels == [stage, stream])
        #expect(HomeContent.filterLabels([stream, unused, stage], oshis: oshis) == [stream, stage])
        #expect(HomeContent.filterLabels([stage], oshis: [lumina]).isEmpty)
    }

    @Test("ラベルを選ぶと、そのラベルの推しの予定をまとめて出し、先頭もその中から選ぶ。推しなしの予定は出さない")
    func filterByLabel() {
        let filtered = content(.label(stage.id))
        #expect(filtered.filter == .label(stage.id))
        #expect(filtered.featured?.event.title == "ミナトの誕生日")
        #expect(filtered.upcoming.map(\.event.title) == ["ミナトの誕生日", "大千秋楽"])
        #expect(filtered.emptyState == nil)
        #expect(filtered.filterCaption == "ミナト・レン の予定")
        // 画面の推しは決めない（着せ替えの背景は共通の写真）
        #expect(filtered.selectedOshiID == nil)
    }

    @Test("推しで絞り込んだとき・すべてのときは、添え書きを出さない")
    func noCaptionOutsideLabels() {
        #expect(content(.all).filterCaption == nil)
        #expect(content(.oshi(minato.id)).filterCaption == nil)
        #expect(content(.oshi(minato.id)).selectedOshiID == minato.id)
    }

    @Test("選んでいたラベルが消えたとき・ラベルの推しがいなくなったときは、すべてに戻す")
    func removedLabelFallsBackToAll() {
        let deleted = content(.label(OshiLabel(name: "消したラベル").id))
        #expect(deleted.filter == .all)
        #expect(deleted.upcoming.count == 4)
        #expect(content(.label(unused.id)).filter == .all)
        let detached = content(.label(stream.id), oshis: [lumina, minato, Oshi(id: ren.id, name: "レン", color: .purple)])
        #expect(detached.filter == .all)
        #expect(detached.filterCaption == nil)
    }

    @Test("選んだラベルの推しの予定が無ければ、ラベルの案内を出す")
    func emptyLabel() {
        let filtered = content(.label(stream.id), events: [event("ドーム", oshi: lumina, days: 12)])
        #expect(filtered.emptyState == .noEventsForLabel)
        #expect(filtered.featured == nil)
        #expect(content(.oshi(ren.id), events: [event("ドーム", oshi: lumina, days: 12)]).emptyState == .noEventsForOshi)
    }

    @Test("英語では、添え書きの名前の区切りと文も英語になる")
    func captionInEnglish() {
        #expect(content(.label(stage.id), locale: DomainFixtures.english).filterCaption == "Events for ミナト, レン")
    }
}

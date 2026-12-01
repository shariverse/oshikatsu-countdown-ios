//
//  HomeContent.swift
//  OshiCon
//

import Foundation

/// ホームに出す中身（画面から切り離してテストする）。推しかラベルで絞り込み、先頭の予定・これからの予定・終わった予定に分ける。
nonisolated struct HomeContent: Equatable, Sendable {
    /// ホームの予定の 1 件。
    struct Item: Identifiable, Equatable, Sendable {
        let scheduled: ScheduledEvent
        /// 結び付いた推し。推しなしの予定・推しが見つからない予定は nil。
        let oshi: Oshi?
        /// 文言と日付の書き方の言語。
        let locale: Locale

        var id: OshiEvent.ID {
            scheduled.event.id
        }

        var event: OshiEvent {
            scheduled.event
        }

        /// 塗り・残り日数の文字の色。推しなしの予定は、どの推し色とも紛れない無彩色（Android 版と同じ）。
        var color: OshiColor {
            oshi?.color ?? .black
        }

        /// 行の補足（`10月18日(日) · ミナト`、毎年くり返す予定は `· 毎年`）。
        var supportingText: String {
            "\(EventText.monthDayWeekday(scheduled.occurrenceDay, locale: locale)) · \(detailText)"
        }

        var countdownText: String {
            EventText.countdown(daysUntil: scheduled.daysUntil, status: scheduled.status, locale: locale)
        }

        /// 先頭のカードの見出し（`ピン留め`・`いちばん近い予定`）。
        var featuredBadgeText: String {
            event.isPinned
                ? String(localized: LocalizedStringResource("ピン留め", locale: locale))
                : String(localized: LocalizedStringResource("いちばん近い予定", locale: locale))
        }

        /// 行の読み上げ（`5th LIVE、10月25日 日曜日、ミナト、あと 7 日`）。
        var accessibilityLabel: String {
            EventText.joinedForSpeech(
                [event.title, EventText.spokenMonthDayWeekday(scheduled.occurrenceDay, locale: locale), detailText, countdownText],
                locale: locale
            )
        }

        /// 先頭のカードの読み上げ（`ピン留め、ライブ、ミナト、5th LIVE、あと 7 日、10月25日 日曜日、開演 17:00、東京ドーム`）。
        /// カードに出す順（札・推しの名前・タイトル・残り日数、半券の日付・開始の時刻・会場）に読む。
        var featuredAccessibilityLabel: String {
            var parts = [featuredBadgeText, event.kind.label(locale: locale)]
            if let oshi {
                parts.append(oshi.name)
            }
            parts += [event.title, countdownText, EventText.spokenMonthDayWeekday(scheduled.occurrenceDay, locale: locale)]
            if let startTime = event.startTime {
                parts.append(EventText.startTime(startTime, kind: event.kind, locale: locale))
            }
            if !event.venue.isEmpty {
                parts.append(event.venue)
            }
            return EventText.joinedForSpeech(parts, locale: locale)
        }

        /// 補足の後半（毎年くり返す予定は `毎年`、ほかは推しの名前か `推しなし`）。
        private var detailText: String {
            if event.repeatsYearly {
                return String(localized: LocalizedStringResource("毎年", locale: locale))
            }
            return oshi?.name ?? String(localized: LocalizedStringResource("推しなし", locale: locale))
        }
    }

    /// 何も出す予定が無いときの案内。
    enum EmptyState: Equatable, Sendable {
        /// 予定が 1 件も無い。
        case noEvents
        /// 絞り込んだ推しの予定が無い。
        case noEventsForOshi
        /// 絞り込んだラベルの推しの予定が無い。
        case noEventsForLabel
    }

    /// 絞り込みに出す推し（推しの並びの順）。推しが 1 人もいなければ空で、絞り込みを出さない。
    let oshis: [Oshi]
    /// 絞り込みに出すラベル（ラベルの並びの順）。推しが 1 人も付いていないラベルは出さない（`filterLabels(_:oshis:)`）。
    let labels: [OshiLabel]
    /// 絞り込み。選んでいた推し・ラベルが消えたとき（ラベルの推しがいなくなったときも）は、すべてに戻す。
    let filter: OshiEventFilter
    let featured: Item?
    let upcoming: [Item]
    /// 終わった予定。設定で表示しないときは空。
    let past: [Item]
    let emptyState: EmptyState?
    /// ラベルで絞り込んでいるときに、絞り込みの下に添える文（`ミナト・レン の予定`）。ほかのときは nil。
    let filterCaption: String?

    /// 絞り込み中の推し。すべて・ラベルのときと、選んでいた推しが消えたときは nil。
    var selectedOshiID: Oshi.ID? {
        filter.selectedOshiID
    }

    /// - Parameters:
    ///   - oshis: 推しの並び（`OshiConStore.oshiOrder`）の順。
    ///   - labels: ラベルの並び（`OshiConStore.labelOrder`）の順。
    init(
        events: [OshiEvent],
        oshis: [Oshi],
        labels: [OshiLabel],
        filter: OshiEventFilter,
        showsPastEvents: Bool,
        today: CalendarDay,
        locale: Locale = .app
    ) {
        let oshiByID = Dictionary(oshis.map { ($0.id, $0) }) { first, _ in first }
        let filterLabels = Self.filterLabels(labels, oshis: oshis)
        let validFilter = filter.validated(oshis: oshis, labels: filterLabels)
        let filtered = validFilter.events(events, oshis: oshis)
        let schedule = EventSchedule(events: filtered, today: today)
        let item = { (scheduled: ScheduledEvent) in
            Item(scheduled: scheduled, oshi: scheduled.event.oshiID.flatMap { oshiByID[$0] }, locale: locale)
        }

        self.oshis = oshis
        self.labels = filterLabels
        self.filter = validFilter
        featured = schedule.featured.map(item)
        upcoming = schedule.upcoming.map(item)
        past = showsPastEvents ? schedule.past.map(item) : []
        emptyState = switch (events.isEmpty, filtered.isEmpty, validFilter) {
        case (true, _, _):
            .noEvents
        case (false, true, .label):
            .noEventsForLabel
        case (false, true, _):
            .noEventsForOshi
        case (false, false, _):
            nil
        }
        filterCaption = if case let .label(id) = validFilter {
            OshiLabelText.eventsCaption(of: oshis.filter { $0.labelIDs.contains(id) }, locale: locale)
        } else {
            nil
        }
    }

    /// 推しだけで絞り込む（ラベルを使わない見本。着せ替えの見本のホームなど）。`selectedOshiID` が nil ならすべて。
    init(events: [OshiEvent], oshis: [Oshi], selectedOshiID: Oshi.ID?, showsPastEvents: Bool, today: CalendarDay, locale: Locale = .app) {
        self.init(
            events: events,
            oshis: oshis,
            labels: [],
            filter: selectedOshiID.map(OshiEventFilter.oshi) ?? .all,
            showsPastEvents: showsPastEvents,
            today: today,
            locale: locale
        )
    }

    /// 絞り込みに出すラベル。推しが 1 人も付いていないラベルは、選んでも予定が出ないので出さない。並びは `labels` のまま。
    static func filterLabels(_ labels: [OshiLabel], oshis: [Oshi]) -> [OshiLabel] {
        let attached = Set(oshis.flatMap(\.labelIDs))
        return labels.filter { attached.contains($0.id) }
    }

    /// 絞り込む推し。選んでいた推しが `oshiIDs` に無ければ（削除されたら）nil（すべて）に戻す。
    static func validSelection(_ selectedOshiID: Oshi.ID?, among oshiIDs: [Oshi.ID]) -> Oshi.ID? {
        selectedOshiID.flatMap { oshiIDs.contains($0) ? $0 : nil }
    }
}

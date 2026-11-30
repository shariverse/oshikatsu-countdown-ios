//
//  OshiConStoreTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import SwiftData
import Testing

struct OshiConStoreTests {
    private let container: ModelContainer
    private let store: OshiConStore

    init() throws {
        container = try OshiConStore.makeContainer(.inMemory)
        store = OshiConStore(context: ModelContext(container))
    }

    private func makeEvent(
        title: String = "ライブ",
        oshiID: Oshi.ID? = nil,
        isPinned: Bool = false,
        createdAt: Date = DomainFixtures.date(2026, 10, 1)
    ) -> OshiEvent {
        OshiEvent(
            oshiID: oshiID,
            kind: .live,
            title: title,
            day: DomainFixtures.day(2026, 10, 18),
            isPinned: isPinned,
            createdAt: createdAt
        )
    }

    @Test("推しは追加した順に読む。追加した推しは末尾に並ぶ（登録した時刻が前でも）")
    func oshisInRegistrationOrder() throws {
        try store.save(Oshi(name: "一人目", color: .pink), now: DomainFixtures.date(2026, 10, 2))
        try store.save(Oshi(name: "二人目", color: .blue), now: DomainFixtures.date(2026, 10, 1))
        try store.save(Oshi(name: "三人目", color: .mint, photoFileName: "photo.jpg"), now: DomainFixtures.date(2026, 10, 3))

        let oshis = try store.oshis()
        #expect(oshis.map(\.name) == ["一人目", "二人目", "三人目"])
        #expect(oshis.map(\.color) == [.pink, .blue, .mint])
        #expect(oshis.last?.photoFileName == "photo.jpg")
    }

    @Test("推しの人数は、追加・同じ id の更新・削除のあとも保存した中身どおり")
    func oshiCount() throws {
        #expect(try store.oshiCount() == 0)
        let first = Oshi(name: "一人目")
        try store.save(first, now: DomainFixtures.date(2026, 10, 1))
        try store.save(Oshi(name: "二人目"), now: DomainFixtures.date(2026, 10, 1))
        #expect(try store.oshiCount() == 2)

        var renamed = first
        renamed.name = "一人目くん"
        try store.save(renamed, now: DomainFixtures.date(2026, 10, 2))
        #expect(try store.oshiCount() == 2)

        try store.deleteOshi(id: first.id)
        #expect(try store.oshiCount() == 1)
    }

    @Test("推しを並べ替えると、その順に読む。並べ替えた後に追加した推しは末尾に並ぶ")
    func reorderOshis() throws {
        let first = Oshi(name: "一人目")
        let second = Oshi(name: "二人目")
        let third = Oshi(name: "三人目")
        for oshi in [first, second, third] {
            try store.save(oshi, now: DomainFixtures.date(2026, 10, 1))
        }

        try store.reorderOshis([third.id, first.id, second.id])
        #expect(try store.oshis().map(\.name) == ["三人目", "一人目", "二人目"])

        try store.save(Oshi(name: "四人目"), now: DomainFixtures.date(2026, 10, 2))
        #expect(try store.oshis().map(\.name) == ["三人目", "一人目", "二人目", "四人目"])
    }

    @Test("並べ替えに無い推しは今の並びのまま後ろに置き、知らない id は無視する")
    func reorderOshisWithMissingAndUnknownIDs() throws {
        let first = Oshi(name: "一人目")
        let second = Oshi(name: "二人目")
        let third = Oshi(name: "三人目")
        for oshi in [first, second, third] {
            try store.save(oshi, now: DomainFixtures.date(2026, 10, 1))
        }

        // 並べ替えている間に二人目・三人目が増えた（並べ替えの画面は一人目しか知らない）とき
        try store.reorderOshis([UUID(), first.id])
        #expect(try store.oshis().map(\.name) == ["一人目", "二人目", "三人目"])

        try store.reorderOshis([third.id])
        #expect(try store.oshis().map(\.name) == ["三人目", "一人目", "二人目"])
    }

    @Test("並べ替えた後に推しを削除しても、残りの推しの並びは変わらない")
    func reorderThenDelete() throws {
        let first = Oshi(name: "一人目")
        let second = Oshi(name: "二人目")
        let third = Oshi(name: "三人目")
        for oshi in [first, second, third] {
            try store.save(oshi, now: DomainFixtures.date(2026, 10, 1))
        }
        try store.reorderOshis([second.id, third.id, first.id])

        try store.deleteOshi(id: second.id)
        #expect(try store.oshis().map(\.name) == ["三人目", "一人目"])
    }

    @Test("同じ id の推しを保存すると更新し、登録した順は変えない")
    func updateOshi() throws {
        var first = Oshi(name: "ミナト", color: .pink)
        try store.save(first, now: DomainFixtures.date(2026, 10, 1))
        try store.save(Oshi(name: "ルミナ"), now: DomainFixtures.date(2026, 10, 2))

        first.name = "ミナトくん"
        first.color = .navy
        first.photoFileName = "new.jpg"
        try store.save(first, now: DomainFixtures.date(2026, 10, 3))

        let oshis = try store.oshis()
        #expect(oshis.count == 2)
        #expect(oshis.first == first)
    }

    @Test("予定のすべての項目を保存して読み直せる")
    func eventRoundTrip() throws {
        let oshi = Oshi(name: "ミナト")
        try store.save(oshi, now: DomainFixtures.date(2026, 10, 1))
        let event = OshiEvent(
            oshiID: oshi.id,
            kind: .birthday,
            title: "誕生日",
            day: DomainFixtures.day(2024, 2, 29),
            startTime: TimeOfDay(hour: 23, minute: 59),
            venue: "東京ドーム",
            repeatsYearly: true,
            isPinned: true,
            createdAt: DomainFixtures.date(2026, 10, 1, 12, 34, 56)
        )
        try store.save(event)

        #expect(try store.events() == [event])
        #expect(try store.event(id: event.id) == event)
    }

    @Test("同じ id の予定を保存すると更新する。時刻を外すこともできる")
    func updateEvent() throws {
        var event = makeEvent()
        event.startTime = TimeOfDay(hour: 18, minute: 0)
        try store.save(event)

        event.title = "ライブ 2 日目"
        event.startTime = nil
        event.day = DomainFixtures.day(2026, 10, 19)
        try store.save(event)

        #expect(try store.events() == [event])
    }

    @Test("結び付く推しが見つからない予定は「推しなし」で保存する")
    func eventWithMissingOshi() throws {
        let event = makeEvent(oshiID: UUID())
        try store.save(event)
        #expect(try store.event(id: event.id)?.oshiID == nil)
    }

    @Test("ピン留めは 1 件だけ。別の予定をピン留めすると前のピン留めは外れる")
    func onlyOnePinned() throws {
        let first = makeEvent(title: "1", isPinned: true)
        let second = makeEvent(title: "2")
        try store.save(first)
        try store.save(second)
        #expect(try store.events().filter(\.isPinned).map(\.id) == [first.id])

        try store.setPinned(true, eventID: second.id)
        #expect(try store.events().filter(\.isPinned).map(\.id) == [second.id])

        var third = makeEvent(title: "3")
        third.isPinned = true
        try store.save(third)
        #expect(try store.events().filter(\.isPinned).map(\.id) == [third.id])

        try store.setPinned(false, eventID: third.id)
        #expect(try !store.events().contains(where: \.isPinned))
    }

    @Test("ピン留めした予定をもう一度保存しても、ピン留めは残る")
    func resavingPinnedKeepsPin() throws {
        var event = makeEvent(isPinned: true)
        try store.save(event)
        event.title = "変えた"
        try store.save(event)
        #expect(try store.event(id: event.id)?.isPinned == true)
    }

    @Test("推しを削除すると、結び付いた予定も消える。ほかの推しと推しなしの予定は残る")
    func deleteOshiDeletesEvents() throws {
        let minato = Oshi(name: "ミナト", photoFileName: "minato.jpg")
        let lumina = Oshi(name: "ルミナ")
        try store.save(minato, now: DomainFixtures.date(2026, 10, 1))
        try store.save(lumina, now: DomainFixtures.date(2026, 10, 2))
        let minatoEvents = [makeEvent(title: "ミナト 1", oshiID: minato.id), makeEvent(title: "ミナト 2", oshiID: minato.id)]
        let luminaEvent = makeEvent(title: "ルミナ", oshiID: lumina.id)
        let noOshiEvent = makeEvent(title: "推しなし")
        for event in minatoEvents + [luminaEvent, noOshiEvent] {
            try store.save(event)
        }
        #expect(try store.eventCount(oshiID: minato.id) == 2)

        let deleted = try store.deleteOshi(id: minato.id)
        #expect(deleted?.photoFileName == "minato.jpg")
        #expect(try store.oshis().map(\.id) == [lumina.id])
        #expect(Set(try store.events().map(\.title)) == ["ルミナ", "推しなし"])
        #expect(try store.eventCount(oshiID: minato.id) == 0)

        // 別の context（ウィジェットなど）から読んでも消えている
        let other = OshiConStore(context: ModelContext(container))
        #expect(Set(try other.events().map(\.title)) == ["ルミナ", "推しなし"])
    }

    @Test("推しの予定の件数は、予定の削除・別の推しへの付け替え・推しなしへの変更のあとも保存した中身どおり")
    func eventCountFollowsChanges() throws {
        let minato = Oshi(name: "ミナト")
        let lumina = Oshi(name: "ルミナ")
        try store.save(minato, now: DomainFixtures.date(2026, 10, 1))
        try store.save(lumina, now: DomainFixtures.date(2026, 10, 2))
        var first = makeEvent(title: "1", oshiID: minato.id)
        var second = makeEvent(title: "2", oshiID: minato.id)
        let third = makeEvent(title: "3", oshiID: minato.id)
        for event in [first, second, third] {
            try store.save(event)
        }
        #expect(try store.eventCount(oshiID: minato.id) == 3)

        try store.deleteEvent(id: third.id)
        #expect(try store.eventCount(oshiID: minato.id) == 2)

        first.oshiID = lumina.id
        try store.save(first)
        #expect(try store.eventCount(oshiID: minato.id) == 1)
        #expect(try store.eventCount(oshiID: lumina.id) == 1)

        second.oshiID = nil
        try store.save(second)
        #expect(try store.eventCount(oshiID: minato.id) == 0)
        #expect(try store.eventCount(oshiID: UUID()) == 0)
    }

    @Test("見つからない推し・予定を消しても何もしない")
    func deleteMissing() throws {
        try store.save(makeEvent())
        #expect(try store.deleteOshi(id: UUID()) == nil)
        try store.deleteEvent(id: UUID())
        try store.setPinned(true, eventID: UUID())
        #expect(try store.events().count == 1)
    }

    @Test("予定を削除する")
    func deleteEvent() throws {
        let kept = makeEvent(title: "残す")
        let removed = makeEvent(title: "消す")
        try store.save(kept)
        try store.save(removed)
        try store.deleteEvent(id: removed.id)
        #expect(try store.events() == [kept])
    }

    @Test("保存した値が壊れている予定は読み飛ばす")
    func skipsCorruptedEvents() throws {
        let context = store.context
        let valid = makeEvent()
        try store.save(valid)
        insertStoredEvent(month: 13, day: 1, startMinutes: nil, into: context)
        insertStoredEvent(month: 2, day: 0, startMinutes: nil, into: context)
        insertStoredEvent(month: 2, day: 1, startMinutes: 24 * 60, into: context)
        try context.save()
        #expect(try store.events() == [valid])
    }

    private func insertStoredEvent(month: Int, day: Int, startMinutes: Int?, into context: ModelContext) {
        context.insert(
            StoredEvent(
                id: UUID(),
                oshi: nil,
                kindRawValue: "live",
                title: "壊れた",
                year: 2026,
                month: month,
                day: day,
                startMinutes: startMinutes,
                venue: "",
                repeatsYearly: false,
                isPinned: false,
                createdAt: .now
            )
        )
    }

    @Test("知らない種類・推し色は、その他・既定の推し色として読む")
    func unknownRawValues() throws {
        let context = store.context
        let oshi = StoredOshi(id: UUID(), name: "推し", colorRawValue: "gold", photoFileName: nil, createdAt: .now, sortOrder: 0)
        context.insert(oshi)
        let event = StoredEvent(
            id: UUID(),
            oshi: oshi,
            kindRawValue: "festival",
            title: "フェス",
            year: 2026,
            month: 10,
            day: 18,
            startMinutes: nil,
            venue: "",
            repeatsYearly: false,
            isPinned: false,
            createdAt: .now
        )
        context.insert(event)
        try context.save()
        #expect(try store.oshis().first?.color == .defaultColor)
        #expect(try store.events().first?.kind == .other)
        #expect(try store.events().first?.oshiID == oshi.id)
    }
}

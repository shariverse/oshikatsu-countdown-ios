//
//  OshiConStoreMigrationTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import SwiftData
import Testing

/// 配信済みの版のストアからの移行と、ウィジェットが開く前に見る「移行が要るか」（`OshiConStore.needsMigration(storeAt:)`）のテスト。
struct OshiConStoreMigrationTests {
    /// 配信済みの版のストアに入れる推し。
    private struct ShippedOshi {
        let name: String
        let createdAt: Date
        /// V2 から。V1 では使わない。
        var sortOrder = 0
        var photoFileName: String?
    }

    private let url = FileManager.default.temporaryDirectory
        .appending(path: "OshiConStoreMigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        .appending(path: "OshiCon.store", directoryHint: .notDirectory)

    private func openCurrentStore() throws -> OshiConStore {
        OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
    }

    /// 1.2.0 まで（スキーマの V1）のストアを作る。推しごとに予定を 1 件（18:00 開演のライブ）付ける。
    private func makeV1Store(oshis: [ShippedOshi]) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OshiConSchemaV1.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
        let context = ModelContext(container)
        for oshi in oshis {
            let stored = OshiConSchemaV1.StoredOshi(
                id: UUID(),
                name: oshi.name,
                colorRawValue: OshiColor.navy.rawValue,
                photoFileName: oshi.photoFileName,
                createdAt: oshi.createdAt
            )
            context.insert(stored)
            context.insert(
                OshiConSchemaV1.StoredEvent(
                    id: UUID(),
                    oshi: stored,
                    kindRawValue: EventKind.live.rawValue,
                    title: "\(oshi.name)のライブ",
                    year: 2026,
                    month: 12,
                    day: 24,
                    startMinutes: 18 * 60,
                    venue: "",
                    repeatsYearly: false,
                    isPinned: false,
                    createdAt: oshi.createdAt
                )
            )
        }
        try context.save()
    }

    /// 1.3.0 から 1.4.0 まで（スキーマの V2）のストアを作る。推しごとに予定を 1 件（毎年くり返す誕生日）付け、
    /// 先頭の推しの予定をピン留めする。推しなしの予定も 1 件入れる。
    private func makeV2Store(oshis: [ShippedOshi]) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: OshiConSchemaV2.self)
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
        let context = ModelContext(container)
        let events = oshis.enumerated().map { index, oshi in
            let stored = OshiConSchemaV2.StoredOshi(
                id: UUID(),
                name: oshi.name,
                colorRawValue: OshiColor.mint.rawValue,
                photoFileName: oshi.photoFileName,
                createdAt: oshi.createdAt,
                sortOrder: oshi.sortOrder
            )
            context.insert(stored)
            return OshiConSchemaV2.StoredEvent(
                id: UUID(),
                oshi: stored,
                kindRawValue: EventKind.birthday.rawValue,
                title: "\(oshi.name)の誕生日",
                year: 2000,
                month: 2,
                day: 29,
                startMinutes: nil,
                venue: "東京",
                repeatsYearly: true,
                isPinned: index == 0,
                createdAt: oshi.createdAt
            )
        }
        for event in events + [unassignedV2Event()] {
            context.insert(event)
        }
        try context.save()
    }

    /// V2 のストアに入れる推しなしの予定（23:59 開始）。
    private func unassignedV2Event() -> OshiConSchemaV2.StoredEvent {
        OshiConSchemaV2.StoredEvent(
            id: UUID(),
            oshi: nil,
            kindRawValue: EventKind.other.rawValue,
            title: "推しなしの予定",
            year: 2026,
            month: 12,
            day: 31,
            startMinutes: 23 * 60 + 59,
            venue: "",
            repeatsYearly: false,
            isPinned: false,
            createdAt: DomainFixtures.date(2026, 11, 1)
        )
    }

    /// 移行したストアに V3 のラベルを作って推しに付け、開き直しても残ることを確かめる。
    private func expectLabelsWorkAfterMigration(attachingTo oshiName: String) throws {
        do {
            let store = try openCurrentStore()
            let oshi = try #require(try store.oshis().first { $0.name == oshiName })
            let label = try store.addLabel(named: "LUMINA", now: DomainFixtures.date(2026, 12, 1))
            try store.attachLabel(id: label.id, toOshi: oshi.id)
        }
        let reopened = try openCurrentStore()
        let label = try #require(try reopened.labels().first)
        #expect(label.name == "LUMINA")
        #expect(try reopened.oshis().filter { !$0.labelIDs.isEmpty }.map(\.name) == [oshiName])
    }

    @Test("V1 のストアを開くと移行し、推しは登録した順・写真のファイル名・予定はそのまま残る。移行の後に追加した推しは末尾に並ぶ")
    func migrateFromV1() throws {
        try makeV1Store(oshis: [
            ShippedOshi(name: "二人目", createdAt: DomainFixtures.date(2026, 10, 2), photoFileName: "second.jpg"),
            ShippedOshi(name: "一人目", createdAt: DomainFixtures.date(2026, 10, 1)),
            ShippedOshi(name: "三人目", createdAt: DomainFixtures.date(2026, 10, 3), photoFileName: "third.jpg")
        ])
        #expect(OshiConStore.needsMigration(storeAt: url))

        do {
            let store = try openCurrentStore()
            let oshis = try store.oshis()
            #expect(oshis.map(\.name) == ["一人目", "二人目", "三人目"])
            #expect(oshis.map(\.photoFileName) == [nil, "second.jpg", "third.jpg"])
            #expect(oshis.allSatisfy { $0.color == .navy && $0.labelIDs.isEmpty })
            #expect(try store.labels().isEmpty)
            let events = try store.events()
            #expect(events.count == 3)
            #expect(Set(events.compactMap(\.oshiID)) == Set(oshis.map(\.id)))
            #expect(events.allSatisfy { $0.startTime == TimeOfDay(hour: 18, minute: 0) })

            try store.save(Oshi(name: "四人目"), now: DomainFixtures.date(2026, 9, 1))
            #expect(try store.oshis().map(\.name) == ["一人目", "二人目", "三人目", "四人目"])
        }
        #expect(!OshiConStore.needsMigration(storeAt: url))
        try expectLabelsWorkAfterMigration(attachingTo: "二人目")
    }

    @Test("V2 のストアを開くと移行し、推しの並び順・写真のファイル名・予定はそのまま残り、ラベルはまだ無い")
    func migrateFromV2() throws {
        // 並べ替えた後のストア（並び順が登録した順と違う）
        try makeV2Store(oshis: [
            ShippedOshi(name: "一人目", createdAt: DomainFixtures.date(2026, 10, 1), sortOrder: 2, photoFileName: "first.jpg"),
            ShippedOshi(name: "二人目", createdAt: DomainFixtures.date(2026, 10, 2), sortOrder: 0),
            ShippedOshi(name: "三人目", createdAt: DomainFixtures.date(2026, 10, 3), sortOrder: 1, photoFileName: "third.jpg")
        ])
        #expect(OshiConStore.needsMigration(storeAt: url))

        do {
            let store = try openCurrentStore()
            let oshis = try store.oshis()
            #expect(oshis.map(\.name) == ["二人目", "三人目", "一人目"])
            #expect(oshis.map(\.photoFileName) == [nil, "third.jpg", "first.jpg"])
            #expect(oshis.allSatisfy { $0.color == .mint && $0.labelIDs.isEmpty })
            #expect(try store.labels().isEmpty)

            let events = try store.events()
            #expect(events.count == 4)
            let birthdays = events.filter { $0.oshiID != nil }
            #expect(Set(birthdays.compactMap(\.oshiID)) == Set(oshis.map(\.id)))
            #expect(birthdays.allSatisfy { $0.kind == .birthday && $0.repeatsYearly && $0.day == DomainFixtures.day(2000, 2, 29) })
            #expect(birthdays.allSatisfy { $0.startTime == nil && $0.venue == "東京" })
            let pinned = try #require(events.first { $0.isPinned })
            #expect(pinned.oshiID == oshis.last?.id)
            let unassigned = try #require(events.first { $0.oshiID == nil })
            #expect(unassigned.title == "推しなしの予定")
            #expect(unassigned.startTime == TimeOfDay(hour: 23, minute: 59))

            try store.save(Oshi(name: "四人目"), now: DomainFixtures.date(2026, 9, 1))
            #expect(try store.oshis().map(\.name) == ["二人目", "三人目", "一人目", "四人目"])
        }
        #expect(!OshiConStore.needsMigration(storeAt: url))
        try expectLabelsWorkAfterMigration(attachingTo: "三人目")
    }

    @Test("配信済みの版（V1・V2）のストアは移行が要る（ウィジェットは開かない）。確かめるだけでは移行しない", arguments: [1, 2])
    func shippedStoresNeedMigration(version: Int) throws {
        let oshis = [ShippedOshi(name: "ミナト", createdAt: DomainFixtures.date(2026, 10, 1))]
        if version == 1 {
            try makeV1Store(oshis: oshis)
        } else {
            try makeV2Store(oshis: oshis)
        }
        #expect(OshiConStore.needsMigration(storeAt: url))
        #expect(OshiConStore.needsMigration(storeAt: url))
    }

    @Test("ストアがまだ無ければ、移行は要らない（今の版で作る）")
    func noStoreNeedsNoMigration() {
        #expect(!OshiConStore.needsMigration(storeAt: url))
    }

    @Test("今の版で作ったストアは、ラベルがあっても移行が要らない")
    func currentStoreNeedsNoMigration() throws {
        do {
            let store = try openCurrentStore()
            let label = try store.addLabel(named: "LUMINA", now: .now)
            try store.save(Oshi(name: "ミナト", labelIDs: [label.id]), now: .now)
        }
        #expect(!OshiConStore.needsMigration(storeAt: url))
    }
}

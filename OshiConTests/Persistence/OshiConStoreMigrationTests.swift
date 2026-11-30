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
    private let url = FileManager.default.temporaryDirectory
        .appending(path: "OshiConStoreMigrationTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        .appending(path: "OshiCon.store", directoryHint: .notDirectory)

    /// 1.2.0 まで（スキーマの V1）のストアを作る。
    private func makeV1Store(oshis: [(name: String, createdAt: Date)]) throws {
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
                photoFileName: nil,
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

    @Test("V1 のストアを開くと移行し、推しは登録した順・予定はそのまま残る。移行の後に追加した推しは末尾に並ぶ")
    func migrateFromV1() throws {
        try makeV1Store(oshis: [
            ("二人目", DomainFixtures.date(2026, 10, 2)),
            ("一人目", DomainFixtures.date(2026, 10, 1)),
            ("三人目", DomainFixtures.date(2026, 10, 3))
        ])
        #expect(OshiConStore.needsMigration(storeAt: url))

        do {
            let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
            #expect(try store.oshis().map(\.name) == ["一人目", "二人目", "三人目"])
            let events = try store.events()
            #expect(events.count == 3)
            #expect(Set(events.compactMap(\.oshiID)) == Set(try store.oshis().map(\.id)))
            #expect(events.allSatisfy { $0.startTime == TimeOfDay(hour: 18, minute: 0) })

            try store.save(Oshi(name: "四人目"), now: DomainFixtures.date(2026, 9, 1))
            #expect(try store.oshis().map(\.name) == ["一人目", "二人目", "三人目", "四人目"])
        }
        #expect(!OshiConStore.needsMigration(storeAt: url))
    }

    @Test("ストアがまだ無ければ、移行は要らない（今の版で作る）")
    func noStoreNeedsNoMigration() {
        #expect(!OshiConStore.needsMigration(storeAt: url))
    }

    @Test("今の版で作ったストアは、移行が要らない")
    func currentStoreNeedsNoMigration() throws {
        do {
            let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
            try store.save(Oshi(name: "ミナト"), now: .now)
        }
        #expect(!OshiConStore.needsMigration(storeAt: url))
    }
}

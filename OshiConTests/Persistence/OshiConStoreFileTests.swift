//
//  OshiConStoreFileTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import SwiftData
import Testing

/// ファイルに保存するストアのテスト。
struct OshiConStoreFileTests {
    private let url = FileManager.default.temporaryDirectory
        .appending(path: "OshiConStoreFileTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        .appending(path: "OshiCon.store", directoryHint: .notDirectory)

    @Test("ファイルのストアに保存すると、開き直しても残る")
    func persistsAcrossContainers() throws {
        let oshi = Oshi(name: "ミナト", color: .navy)
        let event = OshiEvent(oshiID: oshi.id, kind: .live, title: "ライブ", day: DomainFixtures.day(2026, 11, 1), createdAt: .now)
        do {
            let container = try OshiConStore.makeContainer(.file(url))
            let store = OshiConStore(context: ModelContext(container))
            try store.save(oshi, now: .now)
            try store.save(event)
        }
        let reopened = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        #expect(try reopened.oshis() == [oshi])
        #expect(try reopened.events() == [event])
    }

    /// 読み取り専用（`allowsSave: false`）で開いたストアは保存で投げるので、それで保存の失敗を起こす。
    @Test("保存に失敗したら変更を取り消して投げ、開き直しても元のまま")
    func saveFailureRollsBack() throws {
        let kept = Oshi(name: "残す")
        do {
            let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
            try store.save(kept, now: .now)
        }
        do {
            let readOnly = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url), allowsSave: false)))
            #expect(throws: (any Error).self) {
                try readOnly.save(Oshi(name: "保存できない"), now: .now)
            }
            // 取り消したので、保存していない変更は残らない。
            // 読み取り専用のストアでは、取り消した後の読み直しが環境によって挿入した推しを返すことがある（CI で再現）ため、
            // 読み直しは開き直したストアで確かめる
            #expect(!readOnly.context.hasChanges)
        }
        let reopened = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        #expect(try reopened.oshis() == [kept])
    }

    @Test("並べ替えた順番は、開き直しても残る")
    func reorderPersistsAcrossContainers() throws {
        let first = Oshi(name: "一人目")
        let second = Oshi(name: "二人目")
        do {
            let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
            try store.save(first, now: .now)
            try store.save(second, now: .now)
            try store.reorderOshis([second.id, first.id])
        }
        let reopened = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        #expect(try reopened.oshis() == [second, first])
    }

    @Test("並べ替えの保存に失敗したら変更を取り消して投げ、開き直しても元の並び")
    func reorderFailureRollsBack() throws {
        let first = Oshi(name: "一人目")
        let second = Oshi(name: "二人目")
        do {
            let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
            try store.save(first, now: .now)
            try store.save(second, now: .now)
        }
        do {
            let readOnly = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url), allowsSave: false)))
            #expect(throws: (any Error).self) {
                try readOnly.reorderOshis([second.id, first.id])
            }
            #expect(!readOnly.context.hasChanges)
        }
        let reopened = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        #expect(try reopened.oshis() == [first, second])
    }

    @Test("ラベルと並べ替えた順番、推しへの付け外しは、開き直しても残る")
    func labelsPersistAcrossContainers() throws {
        let minato = Oshi(name: "ミナト")
        let haru = Oshi(name: "ハル")
        let lumina: OshiLabel
        let unit: OshiLabel
        do {
            let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
            lumina = try store.addLabel(named: "LUMINA", now: .now)
            unit = try store.addLabel(named: "ユニット", now: .now)
            try store.reorderLabels([unit.id, lumina.id])
            try store.save(minato, now: .now)
            try store.save(haru, now: .now)
            try store.attachLabel(id: lumina.id, toOshi: minato.id)
            try store.attachLabel(id: unit.id, toOshi: minato.id)
            try store.attachLabel(id: lumina.id, toOshi: haru.id)
            try store.detachLabel(id: unit.id, fromOshi: minato.id)
        }
        let reopened = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        #expect(try reopened.labels() == [unit, lumina])
        #expect(try reopened.oshis().map(\.labelIDs) == [[lumina.id], [lumina.id]])
    }

    @Test("ラベルの保存に失敗したら変更を取り消して投げ、開き直しても元のまま")
    func labelSaveFailureRollsBack() throws {
        let minato = Oshi(name: "ミナト")
        let lumina: OshiLabel
        let unit: OshiLabel
        do {
            let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
            lumina = try store.addLabel(named: "LUMINA", now: .now)
            unit = try store.addLabel(named: "ユニット", now: .now)
            try store.save(minato, now: .now)
            try store.attachLabel(id: lumina.id, toOshi: minato.id)
        }
        do {
            let readOnly = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url), allowsSave: false)))
            #expect(throws: (any Error).self) {
                try readOnly.addLabel(named: "STELLA", now: .now)
            }
            #expect(throws: (any Error).self) {
                try readOnly.renameLabel(id: lumina.id, to: "LUMINA ユニット")
            }
            #expect(throws: (any Error).self) {
                try readOnly.reorderLabels([unit.id, lumina.id])
            }
            #expect(throws: (any Error).self) {
                try readOnly.attachLabel(id: unit.id, toOshi: minato.id)
            }
            #expect(throws: (any Error).self) {
                try readOnly.save(Oshi(id: minato.id, name: "ミナト", labelIDs: [unit.id]), now: .now)
            }
            // ラベルの削除は確かめない。iOS 17 の SwiftData は、削除を含む保存に失敗した後の取り消し（`rollback()`）で止まる
            // （推し・予定の削除も同じ。ラベルに限らない）ため、iOS 17 の Simulator でテストが落ちる
            #expect(!readOnly.context.hasChanges)
        }
        let reopened = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        #expect(try reopened.labels() == [lumina, unit])
        #expect(try reopened.oshis().map(\.labelIDs) == [[lumina.id]])
    }
}

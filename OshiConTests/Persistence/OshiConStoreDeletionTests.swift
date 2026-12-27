//
//  OshiConStoreDeletionTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import SwiftData
import Testing

/// 推し・予定・ラベルの削除の保存のテスト。
///
/// iOS 17 は別の道（別の context で消して保存できてから消す。#382）を通るので、iOS 17 の Simulator でも流す
/// （iOS 17 の道は iOS 18 から使えないので、新しい OS では通せない。CI は iOS 26 だけ）。
struct OshiConStoreDeletionTests {
    private let url = FileManager.default.temporaryDirectory
        .appending(path: "OshiConStoreDeletionTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        .appending(path: "OshiCon.store", directoryHint: .notDirectory)

    private let minato = Oshi(name: "ミナト", color: .navy)
    private let haru = Oshi(name: "ハル", color: .mint)
    private let minatoLive: OshiEvent
    private let minatoBirthday: OshiEvent
    private let haruLive: OshiEvent
    private let noOshiEvent: OshiEvent

    init() {
        minatoLive = Self.event("ミナトのライブ", oshiID: minato.id)
        minatoBirthday = Self.event("ミナトの誕生日", oshiID: minato.id)
        haruLive = Self.event("ハルのライブ", oshiID: haru.id)
        noOshiEvent = Self.event("推しなしの予定", oshiID: nil)
    }

    private static func event(_ title: String, oshiID: Oshi.ID?) -> OshiEvent {
        OshiEvent(
            oshiID: oshiID,
            kind: .live,
            title: title,
            day: DomainFixtures.day(2026, 12, 24),
            createdAt: DomainFixtures.date(2026, 10, 1)
        )
    }

    /// 推し 2 人（ミナトに予定 2 件、ハルに予定 1 件）と、推しなしの予定 1 件を保存する。
    private func seed(_ location: OshiConStore.Location) throws -> ModelContainer {
        let container = try OshiConStore.makeContainer(location)
        let store = OshiConStore(context: ModelContext(container))
        try store.save(minato, now: DomainFixtures.date(2026, 10, 1))
        try store.save(haru, now: DomainFixtures.date(2026, 10, 2))
        for event in [minatoLive, minatoBirthday, haruLive, noOshiEvent] {
            try store.save(event)
        }
        return container
    }

    /// ファイルのストアにラベル「LUMINA」を作り、`oshis` に付ける。
    private func addLumina(to oshis: [Oshi]) throws -> OshiLabel {
        let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        let label = try store.addLabel(named: "LUMINA", now: DomainFixtures.date(2026, 10, 3))
        for oshi in oshis {
            try store.attachLabel(id: label.id, toOshi: oshi.id)
        }
        return label
    }

    private func reopened() throws -> OshiConStore {
        OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
    }

    /// ストアのファイルとフォルダーを読み取り専用にする（書き込める設定で開いても、保存に失敗する）。戻す処理を返す。
    private func makeStoreFilesReadOnly() throws -> () -> Void {
        let fileManager = FileManager.default
        let directory = url.deletingLastPathComponent()
        let files = try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        for file in files {
            try fileManager.setAttributes([.posixPermissions: 0o444], ofItemAtPath: file.path(percentEncoded: false))
        }
        try fileManager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory.path(percentEncoded: false))
        return {
            try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path(percentEncoded: false))
            for file in files {
                try? fileManager.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path(percentEncoded: false))
            }
        }
    }

    // MARK: - 消せたとき

    @Test("推しを消すと結び付いた予定も消え、ほかの推しと予定は残る。続けて保存でき、開き直しても同じ")
    func deleteOshi() throws {
        _ = try seed(.file(url))
        let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))

        #expect(try store.deleteOshi(id: minato.id) == minato)
        #expect(!store.context.hasChanges)
        #expect(try store.oshis() == [haru])
        #expect(Set(try store.events().map(\.id)) == [haruLive.id, noOshiEvent.id])
        #expect(try store.eventCount(oshiID: minato.id) == 0)
        #expect(try store.eventCount(oshiID: haru.id) == 1)

        let next = Oshi(name: "次の推し")
        try store.save(next, now: DomainFixtures.date(2026, 10, 3))
        try store.save(Self.event("次の推しのライブ", oshiID: next.id))
        #expect(!store.context.hasChanges)

        let reopened = try reopened()
        #expect(try reopened.oshis() == [haru, next])
        #expect(Set(try reopened.events().map(\.title)) == ["ハルのライブ", "推しなしの予定", "次の推しのライブ"])
    }

    @Test("予定を消すと、その予定だけ消え、推しは残る。続けて保存でき、開き直しても同じ")
    func deleteEvent() throws {
        _ = try seed(.file(url))
        let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        // 画面と同じく、先に読んだ予定が context にある状態で消す
        #expect(try store.events().count == 4)

        try store.deleteEvent(id: minatoLive.id)
        try store.deleteEvent(id: noOshiEvent.id)
        #expect(!store.context.hasChanges)
        #expect(try store.oshis() == [minato, haru])
        #expect(Set(try store.events().map(\.id)) == [minatoBirthday.id, haruLive.id])
        #expect(try store.eventCount(oshiID: minato.id) == 1)

        try store.save(Self.event("ミナトの発売日", oshiID: minato.id))
        #expect(try store.eventCount(oshiID: minato.id) == 2)
        #expect(!store.context.hasChanges)

        let reopened = try reopened()
        #expect(try reopened.oshis() == [minato, haru])
        #expect(Set(try reopened.events().map(\.title)) == ["ミナトの誕生日", "ハルのライブ", "ミナトの発売日"])
    }

    @Test("ラベルを付けた推しを消しても、ラベルは残り、ほかの推しには付いたまま。開き直しても同じ")
    func deleteLabeledOshi() throws {
        _ = try seed(.file(url))
        let lumina = try addLumina(to: [minato, haru])
        let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))

        #expect(try store.deleteOshi(id: minato.id)?.id == minato.id)
        #expect(!store.context.hasChanges)
        #expect(try store.labels() == [lumina])
        #expect(try store.oshis().map(\.id) == [haru.id])
        #expect(try store.oshis().map(\.labelIDs) == [[lumina.id]])

        let reopened = try reopened()
        #expect(try reopened.labels() == [lumina])
        #expect(try reopened.oshis().map(\.labelIDs) == [[lumina.id]])
    }

    @Test("ラベルを消すと、付けていた推しから外れ、推しと予定は残る。続けてラベルを付けられ、開き直しても同じ")
    func deleteLabel() throws {
        _ = try seed(.file(url))
        let lumina = try addLumina(to: [minato, haru])
        let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        // 画面と同じく、先に読んだ推しが context にある状態で消す
        #expect(try store.oshis().map(\.labelIDs) == [[lumina.id], [lumina.id]])

        try store.deleteLabel(id: lumina.id)
        #expect(!store.context.hasChanges)
        #expect(try store.labels().isEmpty)
        #expect(try store.oshis() == [minato, haru])
        #expect(try store.events().count == 4)

        let unit = try store.addLabel(named: "ユニット", now: DomainFixtures.date(2026, 10, 4))
        try store.attachLabel(id: unit.id, toOshi: haru.id)
        #expect(!store.context.hasChanges)

        let reopened = try reopened()
        #expect(try reopened.labels() == [unit])
        #expect(try reopened.oshis().map(\.labelIDs) == [[], [unit.id]])
        #expect(try reopened.events().count == 4)
    }

    @Test("メモリ上のストアでも、推しと予定を消せる")
    func deleteInMemory() throws {
        let container = try seed(.inMemory)
        let store = OshiConStore(context: ModelContext(container))

        try store.deleteEvent(id: haruLive.id)
        #expect(try store.deleteOshi(id: minato.id) == minato)
        #expect(!store.context.hasChanges)
        #expect(try store.oshis() == [haru])
        #expect(try store.events().map(\.id) == [noOshiEvent.id])
    }

    // MARK: - 保存に失敗したとき

    /// 読み取り専用（`allowsSave: false`）で開いたストアは保存で投げるので、それで保存の失敗を起こす。
    @Test("読み取り専用のストアで削除の保存に失敗したら投げ、推し・予定・ラベルは元のまま")
    func deleteFailsOnReadOnlyStore() throws {
        _ = try seed(.file(url))
        let lumina = try addLumina(to: [minato])
        do {
            let readOnly = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url), allowsSave: false)))
            #expect(try readOnly.events().count == 4)
            #expect(throws: (any Error).self) {
                try readOnly.deleteOshi(id: minato.id)
            }
            #expect(throws: (any Error).self) {
                try readOnly.deleteEvent(id: haruLive.id)
            }
            #expect(throws: (any Error).self) {
                try readOnly.deleteLabel(id: lumina.id)
            }
            // 読み取り専用のストアでは、取り消した後の読み直しが環境によって変わる（保存の失敗のテストと同じ）ため、
            // 読み直しは開き直したストアで確かめる。同じ context での読み直しは、ファイルに書けないときのテストで確かめる
            #expect(!readOnly.context.hasChanges)
        }
        let reopened = try reopened()
        #expect(try reopened.oshis().map(\.id) == [minato.id, haru.id])
        #expect(try reopened.oshis().map(\.labelIDs) == [[lumina.id], []])
        #expect(try reopened.labels() == [lumina])
        #expect(Set(try reopened.events().map(\.id)) == [minatoLive.id, minatoBirthday.id, haruLive.id, noOshiEvent.id])
    }

    /// 容量が足りないときなどと同じく、書き込める設定で開いたストアの保存に失敗させる。
    @Test("ファイルに書けずに削除の保存に失敗したら投げ、推し・予定・ラベルは元のまま")
    func deleteFailsWhenFileIsNotWritable() throws {
        _ = try seed(.file(url))
        let lumina = try addLumina(to: [minato])
        do {
            let restore = try makeStoreFilesReadOnly()
            defer {
                restore()
            }
            let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
            #expect(try store.events().count == 4)
            #expect(throws: (any Error).self) {
                try store.deleteOshi(id: minato.id)
            }
            #expect(throws: (any Error).self) {
                try store.deleteEvent(id: noOshiEvent.id)
            }
            #expect(throws: (any Error).self) {
                try store.deleteLabel(id: lumina.id)
            }
            #expect(!store.context.hasChanges)
            #expect(try store.oshis().map(\.id) == [minato.id, haru.id])
            #expect(try store.oshis().map(\.labelIDs) == [[lumina.id], []])
            #expect(try store.labels() == [lumina])
            #expect(try store.events().count == 4)
            #expect(try store.eventCount(oshiID: minato.id) == 2)
        }
        let reopened = try reopened()
        #expect(try reopened.oshis().map(\.id) == [minato.id, haru.id])
        #expect(try reopened.oshis().map(\.labelIDs) == [[lumina.id], []])
        #expect(try reopened.labels() == [lumina])
        #expect(Set(try reopened.events().map(\.id)) == [minatoLive.id, minatoBirthday.id, haruLive.id, noOshiEvent.id])
    }

    /// iOS 27 の SwiftData は、取り消した後に読み直していない結び付きに触れる変更がまた失敗すると、2 回目の取り消しで止まる
    /// （`OshiConStore.performChanges(_:)` が取り消した後に読み直して防ぐ）。間で読まずに続けて失敗させる。
    @Test("ラベルと、それを付けた推しの削除に、読み直さずに続けて失敗しても止まらず、元のまま")
    func consecutiveDeleteFailures() throws {
        _ = try seed(.file(url))
        let lumina = try addLumina(to: [minato, haru])
        let restore = try makeStoreFilesReadOnly()
        defer {
            restore()
        }
        let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        for _ in 0..<2 {
            #expect(throws: (any Error).self) {
                try store.deleteLabel(id: lumina.id)
            }
            #expect(throws: (any Error).self) {
                try store.deleteOshi(id: minato.id)
            }
            #expect(throws: (any Error).self) {
                try store.deleteOshi(id: haru.id)
            }
        }
        #expect(!store.context.hasChanges)
        #expect(try store.oshis().map(\.id) == [minato.id, haru.id])
        #expect(try store.oshis().map(\.labelIDs) == [[lumina.id], [lumina.id]])
        #expect(try store.labels() == [lumina])
        #expect(try store.events().count == 4)
    }

    // MARK: - 失敗した直後の読み込み

    // iOS 18・26 の SwiftData は、削除の保存に失敗して取り消した直後の最初の読み込みで、消そうとしたモデルを返さない（2 回目からは返す）。
    // `OshiConStore.performChanges(_:)` が取り消した後に読み直すので抜けない。上の iOS 27 で止まる不具合のテストも、取り消した後の読み直しを
    // 外すと iOS 26 で落ちるが、それは最後に確かめる読み込みがたまたま直後に当たるため。iOS 18・26 で起きることは、ここで名前にして確かめる。
    // どれも、失敗の直後に間で読まずに確かめる。

    /// 画面では、予定の詳細（`@Query(filter:)` で予定を引く）が、消せなかったのに前の画面に戻っていた（#426）。
    @Test("予定の削除の保存に失敗した直後でも、その予定を引ける")
    func eventFoundRightAfterDeleteFailure() throws {
        _ = try seed(.file(url))
        let restore = try makeStoreFilesReadOnly()
        defer {
            restore()
        }
        let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        #expect(throws: (any Error).self) {
            try store.deleteEvent(id: minatoLive.id)
        }
        #expect(try store.event(id: minatoLive.id)?.id == minatoLive.id)
    }

    /// 引けないと「見つからない」として nil を返し、投げない。そうなると呼び出し側（`OshiEditing.delete(oshiID:)`）が、
    /// 残っている推しの背景の写真とステッカーの置き方を消してしまう（画面の操作では、間に一覧の読み込みが入るので起きなかった）。
    @Test("推しの削除の保存に失敗した直後に、もう一度消しても投げる（消せたことにしない）")
    func oshiDeleteRetryThrowsRightAfterFailure() throws {
        _ = try seed(.file(url))
        let restore = try makeStoreFilesReadOnly()
        defer {
            restore()
        }
        let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        #expect(throws: (any Error).self) {
            try store.deleteOshi(id: minato.id)
        }
        #expect(throws: (any Error).self) {
            try store.deleteOshi(id: minato.id)
        }
    }

    @Test("ラベルの削除の保存に失敗した直後に、もう一度消しても投げる（消せたことにしない）")
    func labelDeleteRetryThrowsRightAfterFailure() throws {
        _ = try seed(.file(url))
        let lumina = try addLumina(to: [minato])
        let restore = try makeStoreFilesReadOnly()
        defer {
            restore()
        }
        let store = OshiConStore(context: ModelContext(try OshiConStore.makeContainer(.file(url))))
        #expect(throws: (any Error).self) {
            try store.deleteLabel(id: lumina.id)
        }
        #expect(throws: (any Error).self) {
            try store.deleteLabel(id: lumina.id)
        }
    }
}

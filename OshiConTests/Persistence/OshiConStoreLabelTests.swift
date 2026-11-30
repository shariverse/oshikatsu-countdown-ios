//
//  OshiConStoreLabelTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import SwiftData
import Testing

/// 推しのラベルの保存・削除・並べ替えと、推しへの付け外しのテスト。
struct OshiConStoreLabelTests {
    private let container: ModelContainer
    private let store: OshiConStore
    private let now = DomainFixtures.date(2026, 12, 1)

    init() throws {
        container = try OshiConStore.makeContainer(.inMemory)
        store = OshiConStore(context: ModelContext(container))
    }

    private func labelNames() throws -> [String] {
        try store.labels().map(\.name)
    }

    private func oshi(_ id: Oshi.ID) throws -> Oshi {
        try #require(try store.oshis().first { $0.id == id })
    }

    // MARK: - 作る

    @Test("ラベルは名前を正規化して作り、作った順に並ぶ（登録した時刻が前でも末尾に足す）")
    func addLabelsInCreationOrder() throws {
        let lumina = try store.addLabel(named: "　LUMINA  ", now: DomainFixtures.date(2026, 12, 2))
        try store.addLabel(named: "STELLA", now: DomainFixtures.date(2026, 12, 1))
        try store.addLabel(named: "Hey!  Say!\nJUMP", now: DomainFixtures.date(2026, 12, 3))

        #expect(lumina.name == "LUMINA")
        #expect(try labelNames() == ["LUMINA", "STELLA", "Hey! Say! JUMP"])
        #expect(try store.labels().first == lumina)
    }

    @Test("上限を超えた名前は上限で切って作る。絵文字を途中で切らない")
    func addLabelTruncatesName() throws {
        let family = "👨‍👩‍👧"
        let label = try store.addLabel(named: String(repeating: family, count: 21), now: now)
        #expect(label.name == String(repeating: family, count: 20))
    }

    @Test("同じ名前のラベルは重ねて作らず、今あるラベルを返す（大文字・小文字と全角・半角の違いも同じ名前）")
    func addLabelWithSameNameReturnsExisting() throws {
        let lumina = try store.addLabel(named: "LUMINA", now: now)

        #expect(try store.addLabel(named: "lumina", now: now) == lumina)
        #expect(try store.addLabel(named: " ＬＵＭＩＮＡ ", now: now) == lumina)
        #expect(try labelNames() == ["LUMINA"])
    }

    @Test("空や空白だけの名前のラベルは作らない", arguments: ["", " 　\n"])
    func addLabelWithEmptyNameThrows(name: String) throws {
        #expect(throws: OshiLabelError.emptyName) {
            try store.addLabel(named: name, now: now)
        }
        #expect(try store.labels().isEmpty)
        #expect(!store.context.hasChanges)
    }

    // MARK: - 名前を変える

    @Test("ラベルの名前を変えると、正規化して保存する。付けた推しはそのまま")
    func renameLabel() throws {
        let label = try store.addLabel(named: "LUMINA", now: now)
        let minato = Oshi(name: "ミナト", labelIDs: [label.id])
        try store.save(minato, now: now)

        try store.renameLabel(id: label.id, to: " LUMINA ユニット ")
        #expect(try store.labels() == [OshiLabel(id: label.id, name: "LUMINA ユニット")])
        #expect(try oshi(minato.id).labelIDs == [label.id])
    }

    @Test("自分と同じ名前のうちで、大文字・小文字などを書き換えられる")
    func renameLabelToVariantOfItself() throws {
        let label = try store.addLabel(named: "lumina", now: now)
        try store.renameLabel(id: label.id, to: "LUMINA")
        #expect(try labelNames() == ["LUMINA"])
    }

    @Test("ほかのラベルと同じ名前には変えない")
    func renameLabelToDuplicateThrows() throws {
        try store.addLabel(named: "LUMINA", now: now)
        let stella = try store.addLabel(named: "STELLA", now: now)

        #expect(throws: OshiLabelError.duplicateName) {
            try store.renameLabel(id: stella.id, to: "ｌｕｍｉｎａ")
        }
        #expect(try labelNames() == ["LUMINA", "STELLA"])
    }

    @Test("空や空白だけの名前には変えない")
    func renameLabelToEmptyThrows() throws {
        let label = try store.addLabel(named: "LUMINA", now: now)
        #expect(throws: OshiLabelError.emptyName) {
            try store.renameLabel(id: label.id, to: "　")
        }
        #expect(try labelNames() == ["LUMINA"])
    }

    @Test("見つからないラベルの名前を変えようとしても何もしない")
    func renameMissingLabel() throws {
        try store.addLabel(named: "LUMINA", now: now)
        try store.renameLabel(id: UUID(), to: "STELLA")
        #expect(try labelNames() == ["LUMINA"])
    }

    // MARK: - 消す

    @Test("ラベルを消しても、付けていた推しとほかのラベルは残り、そのラベルだけが外れる")
    func deleteLabelKeepsOshis() throws {
        let lumina = try store.addLabel(named: "LUMINA", now: now)
        let unit = try store.addLabel(named: "ユニット", now: now)
        let minato = Oshi(name: "ミナト", labelIDs: [lumina.id, unit.id])
        let haru = Oshi(name: "ハル", labelIDs: [lumina.id])
        try store.save(minato, now: now)
        try store.save(haru, now: now)

        try store.deleteLabel(id: lumina.id)

        #expect(try store.labels() == [unit])
        #expect(try store.oshis().map(\.name) == ["ミナト", "ハル"])
        #expect(try oshi(minato.id).labelIDs == [unit.id])
        #expect(try oshi(haru.id).labelIDs.isEmpty)
    }

    @Test("見つからないラベルを消そうとしても何もしない")
    func deleteMissingLabel() throws {
        try store.addLabel(named: "LUMINA", now: now)
        try store.deleteLabel(id: UUID())
        #expect(try labelNames() == ["LUMINA"])
    }

    @Test("推しを消しても、付けていたラベルとほかの推しのラベルは残る")
    func deleteOshiKeepsLabels() throws {
        let lumina = try store.addLabel(named: "LUMINA", now: now)
        let minato = Oshi(name: "ミナト", labelIDs: [lumina.id])
        let haru = Oshi(name: "ハル", labelIDs: [lumina.id])
        try store.save(minato, now: now)
        try store.save(haru, now: now)

        try store.deleteOshi(id: minato.id)

        #expect(try store.labels() == [lumina])
        #expect(try store.oshis() == [haru])
        let label = try #require(try store.context.fetch(FetchDescriptor<StoredOshiLabel>()).first)
        #expect(label.oshis.map(\.id) == [haru.id])
    }

    // MARK: - 並べ替える

    @Test("ラベルを並べ替えると、その順に読む。並べ替えた後に作ったラベルは末尾に並ぶ")
    func reorderLabels() throws {
        let lumina = try store.addLabel(named: "LUMINA", now: now)
        let stella = try store.addLabel(named: "STELLA", now: now)
        let nova = try store.addLabel(named: "NOVA", now: now)

        try store.reorderLabels([nova.id, lumina.id, stella.id])
        #expect(try labelNames() == ["NOVA", "LUMINA", "STELLA"])

        try store.addLabel(named: "ユニット", now: now)
        #expect(try labelNames() == ["NOVA", "LUMINA", "STELLA", "ユニット"])
    }

    @Test("並べ替えに無いラベルは今の並びのまま後ろに置き、知らない id は無視する")
    func reorderLabelsWithMissingAndUnknownIDs() throws {
        let lumina = try store.addLabel(named: "LUMINA", now: now)
        try store.addLabel(named: "STELLA", now: now)
        let nova = try store.addLabel(named: "NOVA", now: now)

        try store.reorderLabels([UUID(), lumina.id])
        #expect(try labelNames() == ["LUMINA", "STELLA", "NOVA"])

        try store.reorderLabels([nova.id])
        #expect(try labelNames() == ["NOVA", "LUMINA", "STELLA"])
    }

    @Test("並び順が同じラベルは、登録した時刻 → 名前の順に並ぶ")
    func labelOrderTieBreak() throws {
        let context = store.context
        context.insert(StoredOshiLabel(id: UUID(), name: "B", createdAt: DomainFixtures.date(2026, 12, 2), sortOrder: 0))
        context.insert(StoredOshiLabel(id: UUID(), name: "C", createdAt: DomainFixtures.date(2026, 12, 1), sortOrder: 0))
        context.insert(StoredOshiLabel(id: UUID(), name: "A", createdAt: DomainFixtures.date(2026, 12, 2), sortOrder: 0))
        context.insert(StoredOshiLabel(id: UUID(), name: "D", createdAt: DomainFixtures.date(2026, 11, 1), sortOrder: 1))
        try context.save()

        #expect(try labelNames() == ["C", "A", "B", "D"])
    }

    // MARK: - 推しへの付け外し

    @Test("推しにラベルを付け外しできる。1 人に複数のラベル、1 つのラベルに複数の推しを付けられる")
    func attachAndDetachLabels() throws {
        let lumina = try store.addLabel(named: "LUMINA", now: now)
        let unit = try store.addLabel(named: "ユニット", now: now)
        let minato = Oshi(name: "ミナト")
        let haru = Oshi(name: "ハル")
        try store.save(minato, now: now)
        try store.save(haru, now: now)

        try store.attachLabel(id: lumina.id, toOshi: minato.id)
        try store.attachLabel(id: unit.id, toOshi: minato.id)
        try store.attachLabel(id: lumina.id, toOshi: haru.id)
        // 付いているラベルを付けても重ならない
        try store.attachLabel(id: lumina.id, toOshi: minato.id)
        #expect(try oshi(minato.id).labelIDs == [lumina.id, unit.id])
        #expect(try oshi(haru.id).labelIDs == [lumina.id])
        let storedMinato = try #require(try store.storedOshi(id: minato.id))
        #expect(storedMinato.labels.count == 2)

        try store.detachLabel(id: lumina.id, fromOshi: minato.id)
        // 付いていないラベルを外しても何もしない
        try store.detachLabel(id: lumina.id, fromOshi: minato.id)
        #expect(try oshi(minato.id).labelIDs == [unit.id])
        #expect(try oshi(haru.id).labelIDs == [lumina.id])
        #expect(try store.labels() == [lumina, unit])
    }

    @Test("推しかラベルが見つからなければ、付け外ししない")
    func attachOrDetachMissing() throws {
        let lumina = try store.addLabel(named: "LUMINA", now: now)
        let minato = Oshi(name: "ミナト")
        try store.save(minato, now: now)

        try store.attachLabel(id: UUID(), toOshi: minato.id)
        try store.attachLabel(id: lumina.id, toOshi: UUID())
        try store.detachLabel(id: lumina.id, fromOshi: UUID())
        #expect(try oshi(minato.id).labelIDs.isEmpty)
        #expect(!store.context.hasChanges)
    }

    // MARK: - 推しの保存

    @Test("推しを保存すると、labelIDs のとおりにラベルを付け外しする")
    func saveOshiWithLabels() throws {
        let lumina = try store.addLabel(named: "LUMINA", now: now)
        let unit = try store.addLabel(named: "ユニット", now: now)

        var minato = Oshi(name: "ミナト", labelIDs: [lumina.id, unit.id])
        try store.save(minato, now: now)
        #expect(try store.oshis() == [minato])

        minato.labelIDs = [unit.id]
        try store.save(minato, now: now)
        #expect(try oshi(minato.id).labelIDs == [unit.id])

        minato.labelIDs = []
        try store.save(minato, now: now)
        #expect(try oshi(minato.id).labelIDs.isEmpty)
        #expect(try store.labels() == [lumina, unit])
    }

    @Test("見つからない（削除された）ラベルは、推しの保存で付けない")
    func saveOshiIgnoresUnknownLabels() throws {
        let lumina = try store.addLabel(named: "LUMINA", now: now)
        let minato = Oshi(name: "ミナト", labelIDs: [lumina.id, UUID()])
        try store.save(minato, now: now)
        #expect(try oshi(minato.id).labelIDs == [lumina.id])
    }
}

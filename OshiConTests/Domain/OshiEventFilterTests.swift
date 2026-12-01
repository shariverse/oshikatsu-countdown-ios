//
//  OshiEventFilterTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

struct OshiEventFilterTests {
    private let lumina = OshiLabel(name: "LUMINA")
    private let unit = OshiLabel(name: "ユニット")
    private let empty = OshiLabel(name: "まだ誰もいない")
    private let minato: Oshi
    private let haru: Oshi
    private let sora: Oshi

    init() {
        minato = Oshi(name: "ミナト", labelIDs: [lumina.id, unit.id])
        haru = Oshi(name: "ハル", labelIDs: [lumina.id])
        sora = Oshi(name: "ソラ")
    }

    private var oshis: [Oshi] {
        [minato, haru, sora]
    }

    private var labels: [OshiLabel] {
        [lumina, unit, empty]
    }

    private func event(_ title: String, oshiID: Oshi.ID?) -> OshiEvent {
        OshiEvent(
            oshiID: oshiID,
            kind: .live,
            title: title,
            day: DomainFixtures.day(2026, 12, 24),
            createdAt: DomainFixtures.date(2026, 12, 1)
        )
    }

    private var events: [OshiEvent] {
        [
            event("ミナトのライブ", oshiID: minato.id),
            event("推しなしの予定", oshiID: nil),
            event("ハルの誕生日", oshiID: haru.id),
            event("ソラのライブ", oshiID: sora.id),
            event("消した推しの予定", oshiID: UUID()),
            event("ミナトの発売日", oshiID: minato.id)
        ]
    }

    private func titles(_ filter: OshiEventFilter) -> [String] {
        filter.events(events, oshis: oshis).map(\.title)
    }

    @Test("すべてを選ぶと、推しなしの予定も含めてすべて")
    func all() {
        #expect(titles(.all) == events.map(\.title))
    }

    @Test("推しを選ぶと、その推しの予定だけ")
    func oshi() {
        #expect(titles(.oshi(minato.id)) == ["ミナトのライブ", "ミナトの発売日"])
        #expect(titles(.oshi(sora.id)) == ["ソラのライブ"])
    }

    @Test("ラベルを選ぶと、そのラベルを付けた推しのどれかの予定だけ（並びはそのまま。推しなしの予定は出さない）")
    func label() {
        #expect(titles(.label(lumina.id)) == ["ミナトのライブ", "ハルの誕生日", "ミナトの発売日"])
        #expect(titles(.label(unit.id)) == ["ミナトのライブ", "ミナトの発売日"])
    }

    @Test("推しのいないラベルを選ぶと、予定は無い")
    func labelWithoutOshis() {
        #expect(titles(.label(empty.id)).isEmpty)
    }

    @Test("推しで絞り込んでいるときだけ、画面の推しを決める（ラベルのときは決めない）")
    func selectedOshiID() {
        #expect(OshiEventFilter.all.selectedOshiID == nil)
        #expect(OshiEventFilter.oshi(haru.id).selectedOshiID == haru.id)
        #expect(OshiEventFilter.label(lumina.id).selectedOshiID == nil)
    }

    @Test("予定の追加で選んでおく推しは、推しならその推し、ラベルならそのラベルの並びのいちばん上の推し")
    func preselectedOshiID() {
        #expect(OshiEventFilter.all.preselectedOshiID(oshis: oshis) == nil)
        #expect(OshiEventFilter.oshi(sora.id).preselectedOshiID(oshis: oshis) == sora.id)
        #expect(OshiEventFilter.label(lumina.id).preselectedOshiID(oshis: oshis) == minato.id)
        // 推しの並びが変わると、いちばん上の推しも変わる
        #expect(OshiEventFilter.label(lumina.id).preselectedOshiID(oshis: [sora, haru, minato]) == haru.id)
        #expect(OshiEventFilter.label(empty.id).preselectedOshiID(oshis: oshis) == nil)
    }

    @Test("選んでいた推し・ラベルが削除されたら、すべてに戻す")
    func validated() {
        #expect(OshiEventFilter.all.validated(oshis: oshis, labels: labels) == .all)
        #expect(OshiEventFilter.oshi(haru.id).validated(oshis: oshis, labels: labels) == .oshi(haru.id))
        #expect(OshiEventFilter.label(empty.id).validated(oshis: oshis, labels: labels) == .label(empty.id))

        #expect(OshiEventFilter.oshi(haru.id).validated(oshis: [minato, sora], labels: labels) == .all)
        #expect(OshiEventFilter.label(lumina.id).validated(oshis: oshis, labels: [unit]) == .all)
        #expect(OshiEventFilter.oshi(haru.id).validated(oshis: [], labels: []) == .all)
    }
}

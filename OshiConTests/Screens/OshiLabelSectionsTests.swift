//
//  OshiLabelSectionsTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

struct OshiLabelSectionsTests {
    private let lumina = OshiLabel(name: "LUMINA")
    private let stella = OshiLabel(name: "STELLA")
    private let unit = OshiLabel(name: "ユニット")

    private func names(_ sections: OshiLabelSections) -> [[String]] {
        sections.sections.map { $0.oshis.map(\.name) }
    }

    @Test("節はラベルの並びの順で、節の中は推しの並びの順")
    func sectionsInLabelOrderWithOshiOrder() {
        // 推しの並び（1 位から）: ミナト・ハル・ソラ・リク
        let oshis = [
            Oshi(name: "ミナト", labelIDs: [stella.id]),
            Oshi(name: "ハル", labelIDs: [lumina.id]),
            Oshi(name: "ソラ", labelIDs: [stella.id]),
            Oshi(name: "リク", labelIDs: [lumina.id])
        ]
        let sections = OshiLabelSections(oshis: oshis, labels: [lumina, stella])

        #expect(sections.sections.map(\.label) == [lumina, stella])
        #expect(names(sections) == [["ハル", "リク"], ["ミナト", "ソラ"]])
        #expect(sections.hasLabeledSections)
    }

    @Test("ラベルを複数付けた推しは、それぞれの節に出る")
    func oshiWithLabelsAppearsInEachSection() {
        let oshis = [
            Oshi(name: "ミナト", labelIDs: [lumina.id, unit.id]),
            Oshi(name: "ハル", labelIDs: [lumina.id])
        ]
        let sections = OshiLabelSections(oshis: oshis, labels: [lumina, unit])

        #expect(sections.sections.map(\.id) == [.label(lumina.id), .label(unit.id)])
        #expect(names(sections) == [["ミナト", "ハル"], ["ミナト"]])
    }

    @Test("ラベルの無い推しは最後の節にまとめる")
    func unlabeledOshisInLastSection() {
        let oshis = [
            Oshi(name: "ミナト"),
            Oshi(name: "ハル", labelIDs: [lumina.id]),
            Oshi(name: "ソラ")
        ]
        let sections = OshiLabelSections(oshis: oshis, labels: [lumina])

        #expect(sections.sections.map(\.id) == [.label(lumina.id), .unlabeled])
        #expect(sections.sections.last?.label == nil)
        #expect(names(sections) == [["ハル"], ["ミナト", "ソラ"]])
    }

    @Test("推しのいないラベルの節と、ラベルの無い推しがいないときの最後の節は出さない")
    func omitsEmptySections() {
        let oshis = [Oshi(name: "ミナト", labelIDs: [stella.id])]
        let sections = OshiLabelSections(oshis: oshis, labels: [lumina, stella])

        #expect(sections.sections.map(\.id) == [.label(stella.id)])
    }

    @Test("どの推しにもラベルが付いていなければ、ラベルの無い推しの節だけ")
    func noLabels() {
        let oshis = [Oshi(name: "ミナト"), Oshi(name: "ハル")]

        let withoutLabels = OshiLabelSections(oshis: oshis, labels: [])
        #expect(withoutLabels.sections.map(\.id) == [.unlabeled])
        #expect(names(withoutLabels) == [["ミナト", "ハル"]])
        #expect(!withoutLabels.hasLabeledSections)

        let withUnusedLabel = OshiLabelSections(oshis: oshis, labels: [lumina])
        #expect(withUnusedLabel.sections.map(\.id) == [.unlabeled])
        #expect(!withUnusedLabel.hasLabeledSections)
    }

    @Test("ラベルの一覧に無い（削除された）ラベルは、付いていないものとみなす")
    func ignoresUnknownLabels() {
        let deleted = OshiLabel(name: "消したラベル")
        let oshis = [
            Oshi(name: "ミナト", labelIDs: [deleted.id]),
            Oshi(name: "ハル", labelIDs: [deleted.id, lumina.id])
        ]
        let sections = OshiLabelSections(oshis: oshis, labels: [lumina])

        #expect(sections.sections.map(\.id) == [.label(lumina.id), .unlabeled])
        #expect(names(sections) == [["ハル"], ["ミナト"]])
    }

    @Test("推しがいなければ節も無い")
    func noOshis() {
        let sections = OshiLabelSections(oshis: [], labels: [lumina])
        #expect(sections.sections.isEmpty)
        #expect(!sections.hasLabeledSections)
    }
}

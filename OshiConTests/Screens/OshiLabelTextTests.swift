//
//  OshiLabelTextTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

struct OshiLabelTextTests {
    private let minato = Oshi(name: "ミナト")
    private let ren = Oshi(name: "レン")
    private let stage = OshiLabel(name: "舞台")

    @Test("推しの名前は渡した順に「・」でつなぐ。英語は「, 」")
    func names() {
        #expect(OshiLabelText.names(of: [minato, ren], locale: DomainFixtures.japanese) == "ミナト・レン")
        #expect(OshiLabelText.names(of: [minato], locale: DomainFixtures.japanese) == "ミナト")
        #expect(OshiLabelText.names(of: [], locale: DomainFixtures.japanese).isEmpty)
        #expect(OshiLabelText.names(of: [ren, minato], locale: DomainFixtures.english) == "レン, ミナト")
    }

    @Test("人数は「2 人」。英語は数を変えずに oshi")
    func memberCount() {
        #expect(OshiLabelText.memberCount(0, locale: DomainFixtures.japanese) == "0 人")
        #expect(OshiLabelText.memberCount(2, locale: DomainFixtures.japanese) == "2 人")
        #expect(OshiLabelText.memberCount(1, locale: DomainFixtures.english) == "1 oshi")
        #expect(OshiLabelText.memberCount(3, locale: DomainFixtures.english) == "3 oshi")
    }

    @Test("ホームの添え書きは「ミナト・レン の予定」")
    func eventsCaption() {
        #expect(OshiLabelText.eventsCaption(of: [minato, ren], locale: DomainFixtures.japanese) == "ミナト・レン の予定")
        #expect(OshiLabelText.eventsCaption(of: [minato, ren], locale: DomainFixtures.english) == "Events for ミナト, レン")
    }

    @Test("削除の確認は、外れる推しの名前と人数を出し、推しと予定は消えないと伝える。外れる推しがいなければ後半だけ")
    func deleteMessage() {
        #expect(
            OshiLabelText.deleteMessage(removingFrom: [minato, ren], locale: DomainFixtures.japanese)
                == "ミナト・レン の 2 人から、このラベルが外れます。推しと予定は削除されません。"
        )
        #expect(OshiLabelText.deleteMessage(removingFrom: [], locale: DomainFixtures.japanese) == "推しと予定は削除されません。")
        #expect(
            OshiLabelText.deleteMessage(removingFrom: [minato], locale: DomainFixtures.english)
                == "This label will be removed from ミナト (1). Your oshi and events won't be deleted."
        )
    }

    @Test("見出しは「舞台、ラベル、2 人」、ラベルの無い推しの見出しは「ラベルなし、1 人」と読む")
    func sectionHeaderSpeech() {
        #expect(OshiLabelText.sectionHeaderSpeech(label: stage, memberCount: 2, locale: DomainFixtures.japanese) == "舞台、ラベル、2 人")
        #expect(OshiLabelText.sectionHeaderSpeech(label: nil, memberCount: 1, locale: DomainFixtures.japanese) == "ラベルなし、1 人")
        #expect(OshiLabelText.sectionHeaderSpeech(label: stage, memberCount: 2, locale: DomainFixtures.english) == "舞台, Label, 2 oshi")
    }

    @Test("絞り込みのラベルは「ラベル 舞台」と読み、推しの名前と聞き分けられるようにする")
    func filterSpeech() {
        #expect(OshiLabelText.filterSpeech(label: stage, locale: DomainFixtures.japanese) == "ラベル 舞台")
        #expect(OshiLabelText.filterSpeech(label: stage, locale: DomainFixtures.english) == "Label 舞台")
    }

    @Test("名前の決まりの案内は、上限の文字数を入れる")
    func nameRules() {
        let maxLength = InputField.oshiLabelName.maxLength
        #expect(OshiLabelManageText.nameRule(locale: DomainFixtures.japanese) == "\(maxLength) 文字まで。同じ名前のラベルは作れません")
        #expect(OshiLabelPickerText.newLabelGuide(locale: DomainFixtures.japanese).contains("\(maxLength) 文字まで"))
        #expect(OshiLabelPickerText.newLabelGuide(locale: DomainFixtures.english).contains("Up to \(maxLength) characters"))
        #expect(OshiLabelManageText.nameRule(locale: DomainFixtures.english) == "Up to \(maxLength) characters. Labels can't share a name.")
    }
}

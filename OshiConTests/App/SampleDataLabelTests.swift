//
//  SampleDataLabelTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import SwiftData
import Testing

/// 見本のラベル（起動引数 `-seedSampleLabels`）。
struct SampleDataLabelTests {
    private let today = DomainFixtures.day(2026, 12, 1)
    private let now = DomainFixtures.date(2026, 12, 1, 9, 41)

    @Test("どの言語でも、見本のラベルは 3 つで、名前は入力欄の上限に収まり、同じ名前が無い", arguments: SampleData.Language.allCases)
    func namesFitRules(language: SampleData.Language) {
        let labels = SampleData.labels(language: language)
        #expect(labels.count == 3)
        for label in labels {
            #expect(InputField.oshiLabelName.isValid(label.name), "\(language) \(label.name)")
            #expect(!InputField.oshiLabelName.exceedsLimit(label.name), "\(language) \(label.name)")
            #expect(InputField.oshiLabelName.normalized(label.name) == label.name, "\(language) \(label.name)")
        }
        let values = labels.map { OshiLabel(name: $0.name) }
        for label in values {
            #expect(OshiLabelName.label(named: label.name, in: values, excluding: label.id) == nil, "\(language) \(label.name)")
        }
    }

    @Test("英語以外の言語は、それぞれの言語の名前を用意している", arguments: SampleData.Language.allCases.filter { $0 != .english })
    func everyLanguageHasNames(language: SampleData.Language) {
        #expect(SampleData.LabelNames.byLanguage[language] != nil)
    }

    @Test("声優の推しは 2 つのラベルに付き、アイドルグループとキャラクターの推しには付かない（「ラベルなし」に出る）")
    func roles() {
        let labels = SampleData.labels(language: .japanese)
        #expect(labels.map(\.name) == ["舞台", "配信", "声優"])
        #expect(labels.map(\.roles) == [[.voiceActor, .stageActor], [.streamer, .singer], [.voiceActor]])
        let labeledRoles = Set(labels.flatMap(\.roles))
        #expect(!labeledRoles.contains(.group))
        #expect(!labeledRoles.contains(.character))
    }

    @Test("ストアに入れると、ラベルが見本の並びで入り、役どころの推しに付く")
    @MainActor
    func insertsIntoStore() throws {
        let container = try OshiConStore.makeContainer(.inMemory)
        let sample = SampleData.make(today: today, now: now, language: .japanese)
        SampleData.insert(sample, into: container.mainContext, now: now)
        let oshiIDs = Dictionary(uniqueKeysWithValues: zip(SampleData.Role.allCases, sample.oshis.map(\.id)))
        SampleData.insertLabels(SampleData.labels(language: .japanese), oshiIDs: oshiIDs, into: container.mainContext, now: now)

        let store = OshiConStore(context: container.mainContext)
        let labels = try store.labels()
        #expect(labels.map(\.name) == ["舞台", "配信", "声優"])
        let labelIDsByOshi = Dictionary(uniqueKeysWithValues: try store.oshis().map { ($0.id, $0.labelIDs) })
        let names = { (role: SampleData.Role) in
            Set(labels.filter { labelIDsByOshi[oshiIDs[role] ?? UUID()]?.contains($0.id) ?? false }.map(\.name))
        }
        #expect(names(.voiceActor) == ["舞台", "声優"])
        #expect(names(.stageActor) == ["舞台"])
        #expect(names(.streamer) == ["配信"])
        #expect(names(.singer) == ["配信"])
        #expect(names(.group).isEmpty)
        #expect(names(.character).isEmpty)
    }
}

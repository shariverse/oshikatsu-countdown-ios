//
//  OshiLabelSections.swift
//  OshiCon
//

import Foundation

/// 推しの一覧をラベルでまとめる規則（画面から切り離してテストする）。
///
/// - 節はラベルの並びの順。推しが 1 人もいないラベルの節は出さない
/// - 節の中の推しは、推しの並び（`OshiConStore.oshiOrder`）の順
/// - ラベルを複数付けた推しは、それぞれの節に出る
/// - ラベルの無い推しは、最後の節にまとめる（ラベルの無い推しがいなければ出さない）
nonisolated struct OshiLabelSections: Equatable, Sendable {
    /// 節を見分ける値。
    enum SectionID: Hashable, Sendable {
        case label(OshiLabel.ID)
        /// ラベルの無い推しの節。
        case unlabeled
    }

    /// まとめた節の 1 つ。
    struct Section: Identifiable, Equatable, Sendable {
        /// 節のラベル。ラベルの無い推しの節は nil。
        let label: OshiLabel?
        /// 節の推し。推しの並びの順。
        let oshis: [Oshi]

        var id: SectionID {
            label.map { .label($0.id) } ?? .unlabeled
        }
    }

    let sections: [Section]

    /// ラベルの節が 1 つでもあるか。無ければ（どの推しにもラベルが付いていなければ）、まとめずに今までの一覧で出せる。
    var hasLabeledSections: Bool {
        sections.contains { $0.label != nil }
    }

    /// - Parameters:
    ///   - oshis: 推しの並び（`OshiConStore.oshiOrder`）の順。
    ///   - labels: ラベルの並び（`OshiConStore.labelOrder`）の順。`labels` に無いラベル（削除されたラベル）は、付いていないものとみなす。
    init(oshis: [Oshi], labels: [OshiLabel]) {
        let labeled = labels.compactMap { label -> Section? in
            let members = oshis.filter { $0.labelIDs.contains(label.id) }
            return members.isEmpty ? nil : Section(label: label, oshis: members)
        }
        let knownLabelIDs = Set(labels.map(\.id))
        let unlabeled = oshis.filter { $0.labelIDs.isDisjoint(with: knownLabelIDs) }
        sections = labeled + (unlabeled.isEmpty ? [] : [Section(label: nil, oshis: unlabeled)])
    }
}

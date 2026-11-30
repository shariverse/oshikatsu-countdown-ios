//
//  OshiLabel.swift
//  OshiCon
//

import Foundation

/// 推しのラベル（グループ名・ユニット名など）。推し 1 人に複数のラベルを付けられ（グループとユニットの両方など）、ラベルでまとめて見られる。
///
/// 持つのは名前だけ。並び順は読むときの並び（`OshiConStore.labelOrder`）で表し、色は持たない。
nonisolated struct OshiLabel: Identifiable, Hashable, Sendable {
    let id: UUID
    /// 正規化した名前（`InputField.oshiLabelName`）。
    var name: String

    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

/// ラベルを保存できない理由。
nonisolated enum OshiLabelError: Error, Equatable, Sendable {
    /// 名前が空（空白だけ）。
    case emptyName
    /// 同じ名前のラベルがほかにある（`OshiLabelName.isSameName`）。
    case duplicateName
}

/// ラベルの名前の規則。保存する名前は `InputField.oshiLabelName` で正規化する（空白を潰し、見た目の 1 文字で数えて上限で切る）。
nonisolated enum OshiLabelName {
    /// 同じ名前とみなすか。正規化した後で比べ、大文字・小文字と全角・半角の違いは同じとみなす
    /// （「LUMINA」「lumina」「ＬＵＭＩＮＡ」、「ｷﾝﾌﾟﾘ」「キンプリ」）。ひらがなとカタカナは別の名前。
    static func isSameName(_ lhs: String, _ rhs: String) -> Bool {
        comparisonKey(lhs) == comparisonKey(rhs)
    }

    /// `name` と同じ名前のラベル。名前を変えるときは `excluding` に自分を渡し、自分とは比べない。無ければ nil。
    static func label(named name: String, in labels: [OshiLabel], excluding excludedID: OshiLabel.ID? = nil) -> OshiLabel? {
        let key = comparisonKey(name)
        return labels.first { $0.id != excludedID && comparisonKey($0.name) == key }
    }

    /// 比べるための形。正規化した名前を互換の分解・合成（NFKC。全角の英数字と半角のカナを揃える）にし、大文字・小文字を畳む。
    private static func comparisonKey(_ name: String) -> String {
        InputField.oshiLabelName.normalized(name)
            .precomposedStringWithCompatibilityMapping
            .folding(options: .caseInsensitive, locale: nil)
    }
}

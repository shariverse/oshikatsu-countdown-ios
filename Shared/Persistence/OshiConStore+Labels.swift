//
//  OshiConStore+Labels.swift
//  OshiCon
//

import Foundation
import SwiftData

/// 推しのラベルの保存・削除・並べ替えと、推しへの付け外し。
///
/// 名前は `InputField.oshiLabelName` で正規化して保存し、同じ名前のラベル（`OshiLabelName.isSameName`）は重ねて作らない。
/// 保存・削除に失敗したら投げ、途中の変更は取り消す（推し・予定と同じ）。
extension OshiConStore {
    /// ラベルの並び（ラベルの管理・推しの一覧の節・ホームの絞り込み・推しの編集の選択肢）。推しの並び（`oshiOrder`）と同じく、
    /// 並び順 → 登録した時刻 → 名前。
    static var labelOrder: [SortDescriptor<StoredOshiLabel>] {
        [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt), SortDescriptor(\.name)]
    }

    // MARK: - 読む

    /// ラベルを並び順に。
    func labels() throws -> [OshiLabel] {
        try storedLabels().map(Self.label(from:))
    }

    // MARK: - ラベルの保存・削除

    /// ラベルを作る。名前は正規化して保存し、追加したラベルは末尾に並ぶ。`now` は登録した時刻。
    /// 同じ名前のラベルがすでにあれば、作らずにそのラベルを返す（重ねて作らない）。
    ///
    /// - Throws: 名前が空（空白だけ）なら `OshiLabelError.emptyName`。保存に失敗したらその失敗。
    @discardableResult
    func addLabel(named name: String, now: Date) throws -> OshiLabel {
        let normalizedName = InputField.oshiLabelName.normalized(name)
        guard !normalizedName.isEmpty else {
            throw OshiLabelError.emptyName
        }
        let stored = try storedLabels()
        if let existing = OshiLabelName.label(named: normalizedName, in: stored.map(Self.label(from:))) {
            return existing
        }
        let label = OshiLabel(name: normalizedName)
        try performChanges {
            context.insert(
                StoredOshiLabel(
                    id: label.id,
                    name: label.name,
                    createdAt: now,
                    sortOrder: stored.last.map { $0.sortOrder + 1 } ?? 0
                )
            )
        }
        return label
    }

    /// ラベルの名前を変える。名前は正規化して保存する。大文字・小文字など、自分と同じ名前のうちでの書き換えはできる。
    /// ラベルが見つからなければ何もしない。
    ///
    /// - Throws: 名前が空（空白だけ）なら `OshiLabelError.emptyName`、ほかのラベルと同じ名前なら `OshiLabelError.duplicateName`。
    ///   保存に失敗したらその失敗。
    func renameLabel(id: OshiLabel.ID, to name: String) throws {
        let normalizedName = InputField.oshiLabelName.normalized(name)
        guard !normalizedName.isEmpty else {
            throw OshiLabelError.emptyName
        }
        let stored = try storedLabels()
        guard let target = stored.first(where: { $0.id == id }) else {
            return
        }
        guard OshiLabelName.label(named: normalizedName, in: stored.map(Self.label(from:)), excluding: id) == nil else {
            throw OshiLabelError.duplicateName
        }
        guard target.name != normalizedName else {
            return
        }
        try performChanges {
            target.name = normalizedName
        }
    }

    /// ラベルを消す。付けていた推しは残る（ラベルが外れるだけ）。見つからなければ何もしない。
    func deleteLabel(id: OshiLabel.ID) throws {
        guard try storedLabel(id: id) != nil else {
            return
        }
        try deleteAndSave { context in
            try Self.first(#Predicate<StoredOshiLabel> { $0.id == id }, in: context).map { [$0] } ?? []
        }
    }

    /// ラベルを `ids` の順に並べ替える。`ids` に無いラベル（並べ替えの間に増えたラベルなど）は、今の並びのまま後ろに置く。
    /// 知らない `id` は無視する。
    func reorderLabels(_ ids: [OshiLabel.ID]) throws {
        let ordered = Self.reordered(try storedLabels(), by: ids, id: \.id)
        try performChanges {
            for (index, label) in ordered.enumerated() where label.sortOrder != index {
                label.sortOrder = index
            }
        }
    }

    // MARK: - 推しへの付け外し

    /// 推しにラベルを付ける。付いていれば何もしない。推しかラベルが見つからなければ何もしない。
    func attachLabel(id labelID: OshiLabel.ID, toOshi oshiID: Oshi.ID) throws {
        guard let oshi = try storedOshi(id: oshiID), let label = try storedLabel(id: labelID),
              !oshi.labels.contains(where: { $0.id == labelID }) else {
            return
        }
        try performChanges {
            oshi.labels.append(label)
        }
    }

    /// 推しからラベルを外す。付いていなければ何もしない。推しかラベルが見つからなければ何もしない。
    func detachLabel(id labelID: OshiLabel.ID, fromOshi oshiID: Oshi.ID) throws {
        guard let oshi = try storedOshi(id: oshiID), oshi.labels.contains(where: { $0.id == labelID }) else {
            return
        }
        try performChanges {
            oshi.labels.removeAll { $0.id == labelID }
        }
    }

    /// 推しのラベルを `ids` のとおりにする（推しの保存の中で使う。保存はしない）。見つからないラベルは付けない。
    func setLabels(_ ids: Set<OshiLabel.ID>, of oshi: StoredOshi) throws {
        guard Set(oshi.labels.map(\.id)) != ids else {
            return
        }
        oshi.labels = ids.isEmpty ? [] : try storedLabels().filter { ids.contains($0.id) }
    }

    // MARK: - 写し

    static func label(from stored: StoredOshiLabel) -> OshiLabel {
        OshiLabel(id: stored.id, name: stored.name)
    }

    // MARK: - 内部

    private func storedLabels() throws -> [StoredOshiLabel] {
        try context.fetch(FetchDescriptor<StoredOshiLabel>(sortBy: Self.labelOrder))
    }

    private func storedLabel(id: OshiLabel.ID) throws -> StoredOshiLabel? {
        var descriptor = FetchDescriptor<StoredOshiLabel>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}

//
//  OshiConStore.swift
//  OshiCon
//

import CoreData
import Foundation
import os
import SwiftData

/// 推し・予定・ラベルの保存・削除（ラベルの口は `OshiConStore+Labels.swift`）。
///
/// 保存・削除に失敗したら投げ、途中の変更は取り消す（呼び出し側は「保存できませんでした」を出し、入力を残してもう一度押せるようにする）。
/// 取り消しは渡した `ModelContext` の保存していない変更をすべて捨てるので、その context への書き込みはすべてこのストアを通す。
final class OshiConStore {
    private static let logger = Logger(subsystem: "jp.shilokuma.OshiCon", category: "OshiConStore")

    /// ストアの置き場所。
    enum Location {
        /// アプリとウィジェットで共有する App Group のコンテナ。
        case appGroup
        /// メモリ上（テスト・Preview・UI テスト）。
        case inMemory
        /// 指定したファイル（テスト）。
        case file(URL)
    }

    let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    /// 今のスキーマの版。
    static var currentSchema: any VersionedSchema.Type {
        OshiConSchemaV3.self
    }

    /// 推しの並び（推しの一覧・ホームの絞り込み・予定の入力の選択肢）。並び順が同じ推し（V1 から移行した推し）は登録した順。
    static var oshiOrder: [SortDescriptor<StoredOshi>] {
        [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt), SortDescriptor(\.name)]
    }

    /// ストアを開く。iCloud には同期しない（端末の外に送らない）。`allowsSave` はテストで保存を失敗させるために使う。
    static func makeContainer(_ location: Location = .appGroup, allowsSave: Bool = true) throws -> ModelContainer {
        let schema = Schema(versionedSchema: currentSchema)
        let configuration: ModelConfiguration
        switch location {
        case .inMemory:
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, allowsSave: allowsSave, cloudKitDatabase: .none)
        case .appGroup:
            try FileManager.default.createDirectory(at: AppGroupContainer.dataDirectory, withIntermediateDirectories: true)
            configuration = ModelConfiguration(
                schema: schema,
                url: AppGroupContainer.storeURL,
                allowsSave: allowsSave,
                cloudKitDatabase: .none
            )
        case let .file(url):
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            configuration = ModelConfiguration(schema: schema, url: url, allowsSave: allowsSave, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, migrationPlan: OshiConMigrationPlan.self, configurations: configuration)
    }

    /// `url` のストアが古い版で、開くと移行が走るか。ストアがまだ無ければ false（今の版で作る）。
    /// ウィジェットは移行を走らせない（アプリと同時に移行しない）よう、移行が要るストアは開かずに読めないものとして扱う。
    /// 版を読めないときも、開かない側（true）に倒す。
    static func needsMigration(storeAt url: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else {
            return false
        }
        do {
            let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
            guard let model = NSManagedObjectModel.makeManagedObjectModel(for: currentSchema.models) else {
                return true
            }
            return !model.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata)
        } catch {
            logger.error("ストアの版を読めなかった: \(error.localizedDescription)")
            return true
        }
    }

    // MARK: - 読む

    /// 推しを並び順に（先頭が 1 位の推し）。
    func oshis() throws -> [Oshi] {
        try storedOshis().map(Self.oshi(from:))
    }

    /// すべての予定。並びは `EventSchedule` で決める。
    func events() throws -> [OshiEvent] {
        try context.fetch(FetchDescriptor<StoredEvent>()).compactMap(Self.event(from:))
    }

    func event(id: OshiEvent.ID) throws -> OshiEvent? {
        try storedEvent(id: id).flatMap(Self.event(from:))
    }

    /// 推しに結び付いた予定の件数（推しの削除の確認に出す）。関係の配列ではなく、ストアに数えさせる
    /// （予定の削除・付け替えの直後でも、保存した中身どおりに数える）。
    func eventCount(oshiID: Oshi.ID) throws -> Int {
        try context.fetchCount(FetchDescriptor<StoredEvent>(predicate: #Predicate { $0.oshi?.id == oshiID }))
    }

    // MARK: - 推しの保存・削除

    /// 推しを追加するか、同じ `id` の推しを更新する。`now` は追加するときの登録した時刻。追加した推しは末尾に並ぶ。
    /// ラベルは `oshi.labelIDs` のとおりに付け外しする（見つからないラベルは付けない）。
    func save(_ oshi: Oshi, now: Date) throws {
        try performChanges {
            let stored: StoredOshi
            if let existing = try storedOshi(id: oshi.id) {
                stored = existing
                stored.name = oshi.name
                stored.colorRawValue = oshi.color.rawValue
                stored.photoFileName = oshi.photoFileName
            } else {
                let lastOrder = try storedOshis().last?.sortOrder
                stored = StoredOshi(
                    id: oshi.id,
                    name: oshi.name,
                    colorRawValue: oshi.color.rawValue,
                    photoFileName: oshi.photoFileName,
                    createdAt: now,
                    sortOrder: lastOrder.map { $0 + 1 } ?? 0
                )
                // 関係は context に入れてから結ぶ
                context.insert(stored)
            }
            try setLabels(oshi.labelIDs, of: stored)
        }
    }

    /// 推しを `ids` の順に並べ替える（先頭が 1 位の推し）。`ids` に無い推し（並べ替えの間に増えた推しなど）は、今の並びのまま後ろに置く。
    /// 知らない `id` は無視する。
    func reorderOshis(_ ids: [Oshi.ID]) throws {
        let ordered = Self.reordered(try storedOshis(), by: ids, id: \.id)
        try performChanges {
            for (index, oshi) in ordered.enumerated() where oshi.sortOrder != index {
                oshi.sortOrder = index
            }
        }
    }

    /// 推しと、結び付いた予定を消す。付けていたラベルは残る（結び付きだけが消える）。消した推し（写真を消すため）を返す。見つからなければ nil。
    @discardableResult
    func deleteOshi(id: Oshi.ID) throws -> Oshi? {
        guard let stored = try storedOshi(id: id) else {
            return nil
        }
        let deleted = Self.oshi(from: stored)
        try deleteAndSave { context in
            guard let oshi = try Self.first(#Predicate<StoredOshi> { $0.id == id }, in: context) else {
                return []
            }
            // 関係の削除規則（cascade）に任せず明示的に消し、保存の前に消える予定を確定させる
            var models: [any PersistentModel] = oshi.events
            models.append(oshi)
            return models
        }
        return deleted
    }

    // MARK: - 予定の保存・削除

    /// 予定を追加するか、同じ `id` の予定を更新する。ピン留めした予定を保存すると、ほかの予定のピン留めは外れる。
    /// 結び付く推しが見つからなければ「推しなし」として保存する。
    func save(_ event: OshiEvent) throws {
        try performChanges {
            let oshi = try event.oshiID.flatMap { try storedOshi(id: $0) }
            let stored: StoredEvent
            if let existing = try storedEvent(id: event.id) {
                stored = existing
            } else {
                stored = StoredEvent(
                    id: event.id,
                    oshi: nil,
                    kindRawValue: event.kind.rawValue,
                    title: event.title,
                    year: event.day.year,
                    month: event.day.month,
                    day: event.day.day,
                    startMinutes: nil,
                    venue: event.venue,
                    repeatsYearly: event.repeatsYearly,
                    isPinned: false,
                    createdAt: event.createdAt
                )
                context.insert(stored)
            }
            stored.oshi = oshi
            stored.kindRawValue = event.kind.rawValue
            stored.title = event.title
            stored.year = event.day.year
            stored.month = event.day.month
            stored.day = event.day.day
            stored.startMinutes = event.startTime?.minutesSinceMidnight
            stored.venue = event.venue
            stored.repeatsYearly = event.repeatsYearly
            if event.isPinned {
                try unpinAll(except: event.id)
            }
            stored.isPinned = event.isPinned
        }
    }

    func deleteEvent(id: OshiEvent.ID) throws {
        guard try storedEvent(id: id) != nil else {
            return
        }
        try deleteAndSave { context in
            try Self.first(#Predicate<StoredEvent> { $0.id == id }, in: context).map { [$0] } ?? []
        }
    }

    /// ピン留めを切り替える。ピン留めすると、ほかの予定のピン留めは外れる。
    func setPinned(_ isPinned: Bool, eventID: OshiEvent.ID) throws {
        guard let stored = try storedEvent(id: eventID) else {
            return
        }
        try performChanges {
            if isPinned {
                try unpinAll(except: eventID)
            }
            stored.isPinned = isPinned
        }
    }

    // MARK: - 写し

    static func oshi(from stored: StoredOshi) -> Oshi {
        Oshi(
            id: stored.id,
            name: stored.name,
            color: OshiColor(rawValue: stored.colorRawValue) ?? .defaultColor,
            photoFileName: stored.photoFileName,
            labelIDs: Set(stored.labels.map(\.id))
        )
    }

    /// 保存した値が壊れていて写せない予定は nil（読み飛ばす）。
    static func event(from stored: StoredEvent) -> OshiEvent? {
        guard (1...9_999).contains(stored.year), (1...12).contains(stored.month), stored.day >= 1 else {
            logger.error("日付が範囲外の予定を読み飛ばす: \(stored.year)-\(stored.month)-\(stored.day)")
            return nil
        }
        let startTime: TimeOfDay?
        if let minutes = stored.startMinutes {
            guard (0..<24 * 60).contains(minutes) else {
                logger.error("時刻が範囲外の予定を読み飛ばす: \(minutes)")
                return nil
            }
            startTime = TimeOfDay(hour: minutes / 60, minute: minutes % 60)
        } else {
            startTime = nil
        }
        return OshiEvent(
            id: stored.id,
            oshiID: stored.oshi?.id,
            kind: EventKind(rawValue: stored.kindRawValue) ?? .other,
            title: stored.title,
            day: CalendarDay(year: stored.year, month: stored.month, day: stored.day),
            startTime: startTime,
            venue: stored.venue,
            repeatsYearly: stored.repeatsYearly,
            isPinned: stored.isPinned,
            createdAt: stored.createdAt
        )
    }

    // MARK: - 内部

    /// `items`（今の並び）を `ids` の順に並べ替えた並び。`ids` に無いもの（並べ替えの間に増えたものなど）は今の並びのまま後ろに置き、
    /// 知らない `id` は無視する。
    static func reordered<Item>(_ items: [Item], by ids: [UUID], id: (Item) -> UUID) -> [Item] {
        let position = Dictionary(ids.enumerated().map { ($1, $0) }) { first, _ in first }
        // 並べ替えるものを先に、残りを今の並びのまま後ろに（sorted は安定なので、同じ位置のものは今の並びを保つ）
        return items.enumerated()
            .sorted { lhs, rhs in
                (position[id(lhs.element)] ?? ids.count, lhs.offset) < (position[id(rhs.element)] ?? ids.count, rhs.offset)
            }
            .map(\.element)
    }

    private func storedOshis() throws -> [StoredOshi] {
        try context.fetch(FetchDescriptor<StoredOshi>(sortBy: Self.oshiOrder))
    }

    /// ラベルの口（`OshiConStore+Labels.swift`）からも使う。
    func storedOshi(id: Oshi.ID) throws -> StoredOshi? {
        var descriptor = FetchDescriptor<StoredOshi>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func storedEvent(id: OshiEvent.ID) throws -> StoredEvent? {
        var descriptor = FetchDescriptor<StoredEvent>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// `context` の中で `predicate` に合う最初のモデル。ラベルの口（`OshiConStore+Labels.swift`）からも使う。
    static func first<Model: PersistentModel>(_ predicate: Predicate<Model>, in context: ModelContext) throws -> Model? {
        var descriptor = FetchDescriptor<Model>(predicate: predicate)
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// 削除を保存する。失敗したら投げ、消す前のままにする。
    ///
    /// `models` は受け取った context の中の消すモデルを引いて返す（消さない）。iOS 17 では、渡された context と別の context で呼ぶ。
    /// ラベルの口（`OshiConStore+Labels.swift`）からも使う。
    func deleteAndSave(_ models: (ModelContext) throws -> [any PersistentModel]) throws {
        if #available(iOS 18, *) {
            try performChanges {
                for model in try models(context) {
                    context.delete(model)
                }
            }
        } else {
            try deleteAndSaveInSeparateContextFirst(models)
        }
    }

    /// iOS 17 の削除の保存。別の context で消して保存できてから、渡された context でも同じモデルを消して保存する。
    ///
    /// iOS 17 の SwiftData は、削除を含む保存に失敗した後の取り消し（`rollback()`）で止まる（`EXC_BREAKPOINT`。#382）。
    /// 先に別の context で保存を確かめ、失敗したら別の context ごと捨てて、渡された context には削除を持ち込まない（取り消さずに済む）。
    /// - 別の context だけで消すと、渡された context には消えたことが届かず、残ったモデルを読んだ所で止まるので、渡された context でも消す
    /// - `UndoManager` の `undo()` で戻す形は、推しと予定の関係が戻らないので使わない
    /// - iOS 18 からはこの形を使えない（別の context で消したモデルを渡された context で消すと、SwiftData がモデルを無効にして止まる）
    private func deleteAndSaveInSeparateContextFirst(_ models: (ModelContext) throws -> [any PersistentModel]) throws {
        // 別の context で保存した後は、ストアから引き直せない（消えている）ので、渡された context の消すモデルを先に引いておく
        let targets = try models(context)
        let separate = ModelContext(context.container)
        separate.autosaveEnabled = false
        for model in try models(separate) {
            separate.delete(model)
        }
        // 保存に失敗したら別の context ごと捨てる。渡された context は何も変えていないので、取り消さずに済む
        try separate.save()
        // ストアからは消えた。渡された context でも消して保存し、画面（`@Query`）に消えたことを知らせる
        for model in targets {
            context.delete(model)
        }
        do {
            try context.save()
        } catch {
            // ストアからは消えているので投げない（呼び出し側は写真なども消す）。取り消すと止まるので、消したまま次の保存に任せる
            // （ストアに無い行を消す保存は通る）
            Self.logger.error("削除した後に context を保存できなかった: \(error.localizedDescription)")
        }
    }

    private func unpinAll(except id: OshiEvent.ID) throws {
        let pinned = try context.fetch(FetchDescriptor<StoredEvent>(predicate: #Predicate { $0.isPinned && $0.id != id }))
        for event in pinned {
            event.isPinned = false
        }
    }

    /// 変更を保存する。失敗したら変更を取り消して投げる。ラベルの口（`OshiConStore+Labels.swift`）からも使う。
    func performChanges(_ changes: () throws -> Void) throws {
        do {
            try changes()
            try context.save()
        } catch {
            context.rollback()
            loadRelationships()
            throw error
        }
    }

    /// 取り消した後に、推し・予定・ラベルの結び付きを読み直しておく。
    ///
    /// SwiftData の、取り消した後の 2 つの不具合を防ぐ。iOS 18・26・27 のどれでも要るので、OS の版で分けない。
    /// - iOS 27: 取り消すと結び付きは「まだ読んでいない」状態に戻る。その結び付きに反対の側から触れる次の変更も保存に失敗すると
    ///   （推しの削除の後にラベルの削除、またはその逆）、2 回目の `rollback()` で未読の値を配列として扱って止まる
    ///   （`Could not cast value of type 'DefaultStoreSnapshotValueFuture' to 'Array<…>'`）。読んでおけば止まらない
    /// - iOS 18・26: 削除の保存に失敗して取り消した直後の最初の読み込みが、消そうとしたモデルを返さない（2 回目からは返す）。
    ///   画面では、予定の詳細が消せなかったのに閉じ、ストアでは削除をやり直すと「見つからない」として投げずに戻っていた（#426）。
    ///   ここで先に読んでおくと、後の読み込みは抜けない
    ///
    /// 読めなくても、元の失敗を伝えるほうを優先して投げない。
    private func loadRelationships() {
        do {
            for oshi in try context.fetch(FetchDescriptor<StoredOshi>()) {
                _ = (oshi.labels.count, oshi.events.count)
            }
            for label in try context.fetch(FetchDescriptor<StoredOshiLabel>()) {
                _ = label.oshis.count
            }
        } catch {
            Self.logger.error("取り消した後に結び付きを読み直せなかった: \(error.localizedDescription)")
        }
    }
}

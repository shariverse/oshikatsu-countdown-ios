//
//  OshiEventFilter.swift
//  OshiCon
//

import Foundation

/// 予定の絞り込み（ホームの絞り込み）。すべて・推し 1 人・ラベル 1 つのどれかを選ぶ。
nonisolated enum OshiEventFilter: Hashable, Sendable {
    /// すべての予定（推しなしの予定も含む）。
    case all
    /// その推しの予定。
    case oshi(Oshi.ID)
    /// そのラベルを付けた推しのどれかの予定。推しなしの予定は出さない。
    case label(OshiLabel.ID)

    /// 選んでいた推し・ラベルが削除されたら、すべてに戻した絞り込み。
    func validated(oshis: [Oshi], labels: [OshiLabel]) -> Self {
        switch self {
        case .all:
            .all
        case let .oshi(id):
            oshis.contains { $0.id == id } ? self : .all
        case let .label(id):
            labels.contains { $0.id == id } ? self : .all
        }
    }

    /// 推しで絞り込んでいるときの、その推し。すべて・ラベルのときは nil（画面の推しを決めない。着せ替えの背景は共通の写真にする）。
    var selectedOshiID: Oshi.ID? {
        if case let .oshi(id) = self {
            return id
        }
        return nil
    }

    /// 予定の追加で選んでおく推し。推しを選んでいればその推し、ラベルを選んでいれば、そのラベルを付けた推しのうち並びのいちばん上の推し。
    /// すべてのときと、ラベルの推しがいないときは nil（予定の入力が先頭の推しを選ぶ）。
    ///
    /// - Parameter oshis: 推しの並び（`OshiConStore.oshiOrder`）の順。
    func preselectedOshiID(oshis: [Oshi]) -> Oshi.ID? {
        switch self {
        case .all:
            nil
        case let .oshi(id):
            id
        case let .label(id):
            oshis.first { $0.labelIDs.contains(id) }?.id
        }
    }

    /// 絞り込んだ予定（並びは変えない）。推しが見つからない予定は、推しなしの予定と同じく、推しやラベルを選んだときには出さない。
    ///
    /// - Parameter oshis: 推し（ラベルを選んだときに、どの推しにそのラベルが付いているかを見る）。
    func events(_ events: [OshiEvent], oshis: [Oshi]) -> [OshiEvent] {
        switch self {
        case .all:
            return events
        case let .oshi(id):
            return events.filter { $0.oshiID == id }
        case let .label(id):
            let oshiIDs = Set(oshis.filter { $0.labelIDs.contains(id) }.map(\.id))
            return events.filter { $0.oshiID.map(oshiIDs.contains) ?? false }
        }
    }
}

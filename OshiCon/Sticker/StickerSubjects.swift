//
//  StickerSubjects.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 写真の中に見つかった被写体（Vision の前景のインスタンス）。被写体ごとのマスクを持つ。
///
/// 被写体の番号は `masks` の添字（0 から）。マスクはどれも作業用の画像と同じ大きさ。
nonisolated struct StickerSubjects: Equatable, Sendable {
    /// 被写体とみなす不透明度（タップした点の被写体を選ぶとき）。
    static let hitThreshold: UInt8 = 128

    let width: Int
    let height: Int
    /// 被写体ごとのマスク（1 つ以上）。
    let masks: [StickerMask]

    /// 被写体ごとのマスクから作る。不透明な画素が 1 つも無いマスクは除く。残らない・大きさがそろわなければ nil。
    init?(masks: [StickerMask]) {
        guard let first = masks.first,
              masks.allSatisfy({ $0.width == first.width && $0.height == first.height }) else {
            return nil
        }
        let visible = masks.filter { $0.bounds(threshold: 1) != nil }
        guard !visible.isEmpty else {
            return nil
        }
        width = first.width
        height = first.height
        self.masks = visible
    }

    /// 被写体の数。
    var count: Int {
        masks.count
    }

    /// 選んだ被写体を合わせたマスク。何も選んでいなければ空（すべて透明）。
    func mask(for selection: StickerSubjectSelection) -> StickerMask {
        let chosen = masks.indices.filter { selection.contains($0) }
        var merged = StickerMask(width: width, height: height)
        for index in chosen {
            merged = merged.union(masks[index]) ?? merged
        }
        return merged
    }

    /// 点 `point`（作業用の画像の座標。左上が原点）にある被写体の番号。
    ///
    /// その点の画素で不透明度が `hitThreshold` 以上の被写体があれば、いちばん不透明なもの。
    /// 無ければ、点から `tolerance`（画素）以内でいちばん近い被写体の画素の被写体（指の太さのぶんずれても選べるように）。どれも無ければ nil。
    func subject(at point: CGPoint, tolerance: CGFloat = 0) -> Int? {
        // 許す幅は画像の長い辺まで（大きすぎる値でいつまでも探さない）。点が許す幅より画像から離れていれば、被写体は無い
        let reach = tolerance.isFinite ? Int(min(max(tolerance, 0), CGFloat(max(width, height))).rounded(.up)) : 0
        let margin = CGFloat(reach + 1)
        guard point.x.isFinite, point.y.isFinite,
              (-margin...(CGFloat(width) + margin)).contains(point.x),
              (-margin...(CGFloat(height) + margin)).contains(point.y) else {
            return nil
        }
        let centerX = Int(point.x.rounded(.down))
        let centerY = Int(point.y.rounded(.down))
        var best: Hit?
        for offsetY in -reach...reach {
            for offsetX in -reach...reach {
                let distance = offsetX * offsetX + offsetY * offsetY
                guard distance <= reach * reach,
                      let strongest = strongestSubject(x: centerX + offsetX, y: centerY + offsetY) else {
                    continue
                }
                let hit = Hit(index: strongest.index, distance: distance, level: strongest.level)
                if let current = best, !hit.isCloser(than: current) {
                    continue
                }
                best = hit
            }
        }
        return best?.index
    }

    /// タップした点の近くで見つけた被写体の画素。
    private struct Hit {
        let index: Int
        /// 点からの距離の 2 乗（画素）。
        let distance: Int
        let level: UInt8

        /// `other` より近いか（同じ距離なら、より不透明か）。
        func isCloser(than other: Self) -> Bool {
            distance < other.distance || (distance == other.distance && level > other.level)
        }
    }

    /// 画素 (x, y) で、不透明度が `hitThreshold` 以上の被写体のうちいちばん不透明なもの。
    private func strongestSubject(x: Int, y: Int) -> (index: Int, level: UInt8)? {
        var strongest: (index: Int, level: UInt8)?
        for (index, mask) in masks.enumerated() {
            let level = mask[x, y]
            if level >= Self.hitThreshold, level > strongest?.level ?? 0 {
                strongest = (index, level)
            }
        }
        return strongest
    }
}

/// どの被写体をステッカーにするか。
nonisolated enum StickerSubjectSelection: Hashable, Sendable {
    /// 見つかった被写体をすべて。
    case all
    /// 番号（`StickerSubjects.masks` の添字）で選んだ被写体。空なら何も選ばない。
    case subjects(Set<Int>)

    /// 番号 `index` の被写体を選んでいるか。
    func contains(_ index: Int) -> Bool {
        switch self {
        case .all:
            true
        case .subjects(let indices):
            indices.contains(index)
        }
    }

    /// 番号 `index` の被写体を選ぶ・外す（`count` は被写体の数）。すべてを選んだら `.all` にする。
    func toggling(_ index: Int, count: Int) -> Self {
        let all = Set(0..<count)
        var indices: Set<Int> = switch self {
        case .all:
            all
        case .subjects(let selected):
            selected.intersection(all)
        }
        if indices.contains(index) {
            indices.remove(index)
        } else if all.contains(index) {
            indices.insert(index)
        }
        return indices == all ? .all : .subjects(indices)
    }
}

/// 被写体を探した結果。
nonisolated enum StickerDetectionResult: Equatable, Sendable {
    /// 被写体が見つかった。
    case found(StickerSubjects)
    /// 写真を読めたが、被写体が見つからなかった。
    case noSubject
    /// 探せなかった。
    case failed(StickerDetectionFailure)
}

/// 被写体を探せなかった理由。
nonisolated enum StickerDetectionFailure: Error, Equatable, Sendable {
    /// 探している間に取り消された。
    case cancelled
    /// Vision の要求が失敗した（`VNErrorCode` の値。Simulator では 9 の「Could not create inference context」）。
    case vision(code: Int)
    /// 返ってきたマスクが読めない・大きさが写真と合わない。
    case unexpectedMask
}

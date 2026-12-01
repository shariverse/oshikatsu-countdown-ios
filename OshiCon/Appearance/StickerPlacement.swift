//
//  StickerPlacement.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// ステッカーを置く画面。置き方は画面ごとに別々に持つ（地の空き方が違うため）。
nonisolated enum StickerScreen: String, CaseIterable, Codable, Sendable {
    /// ホーム。
    case home
    /// 予定の詳細（上の写真が溶け始める所より下の地にだけ映る）。
    case eventDetail
}

/// 置き方を持つ単位。共通の置き方と、推しごとの置き方がある。
nonisolated enum StickerScope: Hashable, Sendable {
    /// どの推しの画面にも使う（推しごとの置き方が無い推しの画面と、ホームの「すべて」）。
    case common
    /// その推しの画面（ホームの絞り込み・その推しの予定の詳細）だけに使う。
    case oshi(Oshi.ID)

    /// 推しごとの置き方なら、その推しの id。共通なら nil。
    var oshiID: Oshi.ID? {
        switch self {
        case .common:
            nil
        case .oshi(let id):
            id
        }
    }

    init(oshiID: Oshi.ID?) {
        self = oshiID.map(Self.oshi) ?? .common
    }
}

/// 置き方の行き先（画面 × 共通・推しごと）。1 つの行き先に置けるのは `StickerPlacementRules.maxStickersPerTarget` 枚まで。
nonisolated struct StickerPlacementTarget: Hashable, Sendable {
    var screen: StickerScreen
    var scope: StickerScope
}

/// 棚のステッカー（作ったステッカー）。画像は `StickerLibrary` の透過の PNG（白いふちは付けずに保存し、描くときに付ける）。
nonisolated struct ShelfSticker: Codable, Equatable, Identifiable, Sendable {
    /// `StickerLibrary` の中のファイル名（`<UUID>.png`）。
    let fileName: String
    /// 置くときの白いふちの既定（仕上げで選ぶ。置いた後は 1 枚ずつ変えられる）。
    var hasOutline: Bool
    /// 置くときの影の既定。
    var hasShadow: Bool

    var id: String {
        fileName
    }

    init(fileName: String, hasOutline: Bool = true, hasShadow: Bool = true) {
        self.fileName = fileName
        self.hasOutline = hasOutline
        self.hasShadow = hasShadow
    }
}

/// 置いたステッカー 1 枚。位置と大きさは、背景の写真と同じ縦長の枠（`PhotoCrop.backgroundAspectRatio`。`AppearanceBackgroundLayout.photoFrame`）に対する割合で持つ。
///
/// 値は作るときと読むときに範囲に収める（`StickerPlacementRules`）。並びの順が重なり順（後ろほど手前）。
nonisolated struct PlacedSticker: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    /// 棚のステッカーのファイル名（`ShelfSticker.fileName`）。
    let fileName: String
    /// 中心の横の位置（枠の幅に対する割合。0 が左の端、1 が右の端）。
    var centerX: Double {
        didSet { centerX = StickerPlacementRules.position(centerX) }
    }
    /// 中心の縦の位置（枠の高さに対する割合。0 が上の端、1 が下の端）。
    var centerY: Double {
        didSet { centerY = StickerPlacementRules.position(centerY) }
    }
    /// 大きさ。ステッカーの長い辺の、枠の幅に対する割合。
    var size: Double {
        didSet { size = StickerPlacementRules.size(size) }
    }
    /// 傾き（度。時計回り。-180 以上 180 未満）。
    var rotation: Double {
        didSet { rotation = StickerPlacementRules.rotation(rotation) }
    }
    /// 白いふちを付けるか。
    var hasOutline: Bool
    /// 影を落とすか。
    var hasShadow: Bool

    init(
        id: UUID = UUID(),
        fileName: String,
        centerX: Double = 0.5,
        centerY: Double = 0.5,
        size: Double = StickerPlacementRules.defaultSize,
        rotation: Double = 0,
        hasOutline: Bool = true,
        hasShadow: Bool = true
    ) {
        self.id = id
        self.fileName = fileName
        self.centerX = StickerPlacementRules.position(centerX)
        self.centerY = StickerPlacementRules.position(centerY)
        self.size = StickerPlacementRules.size(size)
        self.rotation = StickerPlacementRules.rotation(rotation)
        self.hasOutline = hasOutline
        self.hasShadow = hasShadow
    }

    private enum CodingKeys: String, CodingKey {
        case id, fileName, centerX, centerY, size, rotation, hasOutline, hasShadow
    }

    /// UserDefaults から読む。書いていない・数でない値は既定にし、範囲の外の値は範囲に収める。
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            fileName: try container.decode(String.self, forKey: .fileName),
            centerX: (try? container.decode(Double.self, forKey: .centerX)) ?? 0.5,
            centerY: (try? container.decode(Double.self, forKey: .centerY)) ?? 0.5,
            size: (try? container.decode(Double.self, forKey: .size)) ?? StickerPlacementRules.defaultSize,
            rotation: (try? container.decode(Double.self, forKey: .rotation)) ?? 0,
            hasOutline: (try? container.decode(Bool.self, forKey: .hasOutline)) ?? true,
            hasShadow: (try? container.decode(Bool.self, forKey: .hasShadow)) ?? true
        )
    }

    /// 棚のステッカー `sticker` を、既定の白いふち・影で置く。
    init(sticker: ShelfSticker, centerX: Double, centerY: Double, size: Double = StickerPlacementRules.defaultSize) {
        self.init(
            fileName: sticker.fileName,
            centerX: centerX,
            centerY: centerY,
            size: size,
            hasOutline: sticker.hasOutline,
            hasShadow: sticker.hasShadow
        )
    }

    /// 枠 `frame`（`AppearanceBackgroundLayout.photoFrame`）の中の中心（pt）。
    func center(in frame: CGRect) -> CGPoint {
        CGPoint(x: frame.minX + frame.width * centerX, y: frame.minY + frame.height * centerY)
    }

    /// 枠 `frame` の中の、ステッカーの長い辺の長さ（pt）。ステッカーはこの長さの正方形に、縦横比のまま収めて描く。
    func side(in frame: CGRect) -> CGFloat {
        frame.width * size
    }

    /// 枠 `frame` の中で、傾けたステッカー（長い辺の正方形）を囲む範囲（pt）。
    func bounds(in frame: CGRect) -> CGRect {
        let radians = rotation * .pi / 180
        let extent = side(in: frame) / 2 * CGFloat(abs(cos(radians)) + abs(sin(radians)))
        let center = center(in: frame)
        return CGRect(x: center.x - extent, y: center.y - extent, width: extent * 2, height: extent * 2)
    }

    /// 枠 `frame` の中で、ステッカー `stickers` をすべて囲む範囲（pt）。置いていなければ nil。
    static func bounds(of stickers: [Self], in frame: CGRect) -> CGRect? {
        stickers.map { $0.bounds(in: frame) }.reduce(nil) { union, rect in
            union.map { $0.union(rect) } ?? rect
        }
    }
}

/// ステッカーの棚と置き方の決まり。画面から切り離してテストする。
nonisolated enum StickerPlacementRules {
    /// 作っておけるステッカーの数（棚の上限）。
    static let maxShelfCount = 50
    /// 1 つの行き先（画面 × 共通・推しごと）に置けるステッカーの数。
    static let maxStickersPerTarget = 10

    /// 大きさ（長い辺の、枠の幅に対する割合）の範囲。小さすぎると指で選べず、大きすぎると書き出した画像（長い辺 1024px）が粗くなる。
    static let sizeRange: ClosedRange<Double> = 0.1...1
    /// 足したときの大きさ。
    static let defaultSize = 0.4

    /// 置く画面ごとの、足したときの中心の縦の位置。予定の詳細は、上の写真の帯より下の、カードの下に見える所に近い所に置く。
    static func defaultCenterY(on screen: StickerScreen) -> Double {
        switch screen {
        case .home:
            0.5
        case .eventDetail:
            0.8
        }
    }

    /// 足すときにずらす量（枠の幅・高さに対する割合）。同じ所に重ならないよう、置いている枚数ぶん右下へずらす。
    static let cascadeOffset = 0.04

    /// 画面 `screen` に、すでに `count` 枚置いているときに足すステッカーの中心。
    static func newCenter(on screen: StickerScreen, existingCount count: Int) -> (x: Double, y: Double) {
        // 5 枚ごとに元の位置に戻す（画面の外へずれていかないように）
        let step = Double(max(count, 0) % 5) * cascadeOffset
        return (x: position(0.5 + step), y: position(defaultCenterY(on: screen) + step))
    }

    /// 中心の位置を枠の中（0〜1）に収める。数でなければ真ん中。
    static func position(_ value: Double) -> Double {
        value.isFinite ? min(max(value, 0), 1) : 0.5
    }

    /// 大きさを範囲に収める。数でなければ既定。
    static func size(_ value: Double) -> Double {
        value.isFinite ? min(max(value, sizeRange.lowerBound), sizeRange.upperBound) : defaultSize
    }

    /// 傾きを -180 以上 180 未満の度にする。数でなければ 0。
    static func rotation(_ value: Double) -> Double {
        guard value.isFinite else {
            return 0
        }
        let wrapped = (value + 180).truncatingRemainder(dividingBy: 360)
        return (wrapped < 0 ? wrapped + 360 : wrapped) - 180
    }
}

/// ステッカーの棚と置き方を、UserDefaults に JSON で読み書きする。読めない項目は飛ばす（1 つ壊れていても、ほかは残す）。
nonisolated enum StickerSettingsCoding {
    /// UserDefaults に書く置き方の 1 つの行き先。
    private struct StoredPlacement: Codable {
        let screen: StickerScreen
        /// 推しごとの置き方なら推しの id。共通なら nil。
        let oshiID: UUID?
        let stickers: [Lossy<PlacedSticker>]
    }

    /// 読めなければ nil にする 1 つの項目。
    private struct Lossy<Value: Codable>: Codable {
        let value: Value?

        init(_ value: Value) {
            self.value = value
        }

        init(from decoder: any Decoder) throws {
            value = try? Value(from: decoder)
        }

        func encode(to encoder: any Encoder) throws {
            try value.encode(to: encoder)
        }
    }

    /// 棚を読む。データが無い・読めなければ空。
    static func shelf(from data: Data?) -> [ShelfSticker] {
        guard let data, let stored = try? JSONDecoder().decode([Lossy<ShelfSticker>].self, from: data) else {
            return []
        }
        return stored.compactMap(\.value)
    }

    /// 置き方を読む。データが無い・読めなければ空。同じ行き先が 2 つあれば、後のほうを使う。
    static func placements(from data: Data?) -> [StickerPlacementTarget: [PlacedSticker]] {
        guard let data, let stored = try? JSONDecoder().decode([Lossy<StoredPlacement>].self, from: data) else {
            return [:]
        }
        return stored.compactMap(\.value).reduce(into: [:]) { result, placement in
            let target = StickerPlacementTarget(screen: placement.screen, scope: StickerScope(oshiID: placement.oshiID))
            result[target] = placement.stickers.compactMap(\.value)
        }
    }

    /// 棚を書くデータ。空なら nil（キーを消す）。
    static func data(shelf: [ShelfSticker]) -> Data? {
        guard !shelf.isEmpty else {
            return nil
        }
        return try? JSONEncoder().encode(shelf)
    }

    /// 置き方を書くデータ。空なら nil（キーを消す）。行き先は画面・推しの id の順に並べる（同じ置き方なら同じデータになる）。
    static func data(placements: [StickerPlacementTarget: [PlacedSticker]]) -> Data? {
        let stored = placements
            .filter { !$0.value.isEmpty }
            .map { StoredPlacement(screen: $0.key.screen, oshiID: $0.key.scope.oshiID, stickers: $0.value.map(Lossy.init)) }
            .sorted { ($0.screen.rawValue, $0.oshiID?.uuidString ?? "") < ($1.screen.rawValue, $1.oshiID?.uuidString ?? "") }
        guard !stored.isEmpty else {
            return nil
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode(stored)
    }
}

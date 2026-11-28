//
//  OshiPhotoDecoration.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 着せ替えの飾り（Plus）の形。推しの写真をこの形にして地に並べる（`OshiPhotoDecorationSprite`）。既定は丸（初めの版の見た目）。
///
/// UserDefaults に生の値で置くので、case の名前は変えない。
nonisolated enum OshiPhotoDecorationShape: String, CaseIterable, Identifiable, Sendable {
    /// 丸く切り抜いた写真。
    case circle
    /// ハートの形に切り抜いた写真。
    case heart
    /// 星の形に切り抜いた写真。
    case star
    /// 缶バッジ（推し色の輪・左上のツヤ・影。ホームの缶バッジ `canBadgeStyle(color:size:)` と同じ見た目）。
    case canBadge
    /// チェキ（白い枠・右下の推し色のハート・影。ホームのチェキ `ChekiPhoto` と同じ見た目）。
    case cheki

    static let `default` = Self.circle

    var id: Self {
        self
    }

    /// 選択肢に出す名前（`丸`・`ハート`・`星`・`缶バッジ`・`チェキ`）。
    func title(locale: Locale = .app) -> String {
        switch self {
        case .circle:
            String(localized: LocalizedStringResource("丸", locale: locale))
        case .heart:
            String(localized: LocalizedStringResource("ハート", locale: locale))
        case .star:
            String(localized: LocalizedStringResource("星", locale: locale))
        case .canBadge:
            String(localized: LocalizedStringResource("缶バッジ", locale: locale))
        case .cheki:
            String(localized: LocalizedStringResource("チェキ", locale: locale))
        }
    }
}

/// 着せ替えの飾り（Plus）の並べ方。既定は「ならべる」（初めの版の互い違いの並び）。`OshiPhotoDecorationLayout` が位置・大きさ・傾きを決める。
///
/// UserDefaults に生の値で置くので、case の名前は変えない。
nonisolated enum OshiPhotoDecorationArrangement: String, CaseIterable, Identifiable, Sendable {
    /// ならべる: 同じ大きさで、行ごとに半分ずらした互い違いの並び。傾けない。
    case grid
    /// ちらす: 互い違いの並びの位置から、決まった種で位置・大きさ・傾きを散らす。
    case scatter

    static let `default` = Self.grid

    var id: Self {
        self
    }

    /// 切り替えに出す名前（`ならべる`・`ちらす`）。
    func title(locale: Locale = .app) -> String {
        switch self {
        case .grid:
            String(localized: LocalizedStringResource("ならべる", locale: locale))
        case .scatter:
            String(localized: LocalizedStringResource("ちらす", locale: locale))
        }
    }
}

/// 着せ替えの飾り（Plus）の形・並べ方・濃さ・量・出す推し。着せ替えの設定（`AppearanceSettings`）に置き、
/// 着せ替えの画面の形の選択・並べ方の切り替え・スライダー・推しごとのスイッチで変える。
nonisolated struct OshiPhotoDecorationStyle: Equatable, Sendable {
    /// 濃さ（丸い写真の不透明度）の範囲。
    static let opacityRange: ClosedRange<Double> = 0.1...1
    /// 濃さの既定。地の上の文字はどの濃さでも板の上に描くので（`AppearanceTextPlate`）、推しが分かる濃さにする。
    static let defaultOpacity = 0.4
    /// 量の範囲。0 は少なめ、1 は丸どうしが接して地を埋め尽くす（`OshiPhotoDecorationLayout`）。
    static let amountRange: ClosedRange<Double> = 0...1
    /// 量の既定。初めの版の散らし方（地のおよそ 9% を覆う）より少し多くする。
    static let defaultAmount = 0.25

    static let `default` = Self()

    /// 丸い写真の不透明度。範囲の外の値は範囲に収める。
    var opacity: Double {
        didSet {
            opacity = Self.clamped(opacity, to: Self.opacityRange, fallback: Self.defaultOpacity)
        }
    }

    /// 丸い写真の量。範囲の外の値は範囲に収める。
    var amount: Double {
        didSet {
            amount = Self.clamped(amount, to: Self.amountRange, fallback: Self.defaultAmount)
        }
    }

    /// 飾りに出さない推しの id。既定は空（すべての推しを出す。新しく登録した推しも出す）。
    var excludedOshiIDs: Set<UUID>

    /// 写真の形。既定は丸。
    var shape: OshiPhotoDecorationShape

    /// 並べ方。既定は「ならべる」。
    var arrangement: OshiPhotoDecorationArrangement

    init(
        opacity: Double = defaultOpacity,
        amount: Double = defaultAmount,
        excludedOshiIDs: Set<UUID> = [],
        shape: OshiPhotoDecorationShape = .default,
        arrangement: OshiPhotoDecorationArrangement = .default
    ) {
        self.opacity = Self.clamped(opacity, to: Self.opacityRange, fallback: Self.defaultOpacity)
        self.amount = Self.clamped(amount, to: Self.amountRange, fallback: Self.defaultAmount)
        self.excludedOshiIDs = excludedOshiIDs
        self.shape = shape
        self.arrangement = arrangement
    }

    /// 推し `oshi` を飾りに出すか。
    func includes(_ oshi: Oshi) -> Bool {
        !excludedOshiIDs.contains(oshi.id)
    }

    private static func clamped(_ value: Double, to range: ClosedRange<Double>, fallback: Double) -> Double {
        value.isNaN ? fallback : min(max(value, range.lowerBound), range.upperBound)
    }
}

/// 着せ替えの飾り（Plus）: 地に、選んだ推しの写真を形（`OshiPhotoDecorationShape`）にして、並べ方（`OshiPhotoDecorationLayout`）のとおりに置く規則。
///
/// - 飾りに出す推し（`OshiPhotoDecorationStyle.excludedOshiIDs` に無い推し）のうち、写真のある推しを、渡した順（推しの並び）に使う
/// - 出す推しに写真のある推しが 1 人もいなければ、テーマの模様（出荷するテーマはハートと十字）のまま
/// - 写真は濃さ（`opacity`）の不透明度で描く。濃くすると地の上の文字が読めなくなるので、飾りを描くときは文字の後ろに板を敷く（`AppearanceRendering.drawsPhotosOnGround`）
nonisolated struct OshiPhotoDecoration: Equatable, Sendable {
    /// 飾りに使う推しの写真 1 枚。推し色は缶バッジの輪とチェキのハートに使う。
    nonisolated struct Photo: Equatable, Sendable {
        let fileName: String
        let color: OshiColor
    }

    /// 並べる推しの写真（渡した順。同じ写真は 1 回だけ）。
    let photos: [Photo]
    /// 写真の不透明度。
    let opacity: Double
    /// 写真の量（`OshiPhotoDecorationLayout`）。
    let amount: Double
    /// 写真の形。
    let shape: OshiPhotoDecorationShape
    /// 並べ方。
    let arrangement: OshiPhotoDecorationArrangement

    /// 推し `oshis`（並べたい順）と、形・並べ方・濃さ・量・出す推し `style` から決める。写真が無い・置き場所の外を指す推しは使わない。
    init(oshis: [Oshi], style: OshiPhotoDecorationStyle = .default) {
        var seen = Set<String>()
        photos = oshis
            .filter(style.includes)
            .compactMap { oshi in
                oshi.photoFileName.flatMap { OshiPhotoLibrary.isValidFileName($0) ? Photo(fileName: $0, color: oshi.color) : nil }
            }
            .filter { seen.insert($0.fileName).inserted }
        opacity = style.opacity
        amount = style.amount
        shape = style.shape
        arrangement = style.arrangement
    }

    /// 並べる推しの写真のファイル名（渡した順）。
    var photoFileNames: [String] {
        photos.map(\.fileName)
    }

    /// 写真を並べるか。写真のある推しがいなければ、テーマの模様のまま。
    var hasPhotos: Bool {
        !photos.isEmpty
    }

    /// 写真を読む一辺（画素）。いちばん大きい飾りの枠（`OshiPhotoDecorationLayout.maxSlotLength`）を画面の倍率 `displayScale` で画素にする。
    /// 並べ方を切り替えても読み直さないよう、並べ方によらず同じ大きさで読む。
    static func decodePixelLength(displayScale: CGFloat) -> Int {
        Int(max((OshiPhotoDecorationLayout.maxSlotLength * max(displayScale, 1)).rounded(.up), 1))
    }

    /// 大きさ `imageSize` の写真で枠 `frame` を覆う、写真を描く枠（縦横比を保ち、中央に置く。はみ出した分は形で切る）。
    static func imageRect(imageSize: CGSize, filling frame: CGRect) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return frame
        }
        let scale = max(frame.width / imageSize.width, frame.height / imageSize.height)
        let width = imageSize.width * scale
        let height = imageSize.height * scale
        return CGRect(x: frame.midX - width / 2, y: frame.midY - height / 2, width: width, height: height)
    }
}

/// 飾りの写真の置き方。量（0〜1）に合わせて、写真の枠（形を収める正方形）の大きさと間隔を変える。
///
/// - ならべる（`grid`）: 行ごとに半分ずらした互い違いの並び（六角形の詰め方）。どの枠も同じ大きさで、傾けない
///   - 量 0: 直径 32pt・間隔 128pt（丸で地のおよそ 6% を覆う）。量の既定 0.25 で、直径 40pt・間隔 112pt（およそ 12%）
///   - 量 1: 直径 64pt・間隔 64pt。丸どうしが接して、地を埋め尽くす（およそ 91%）
/// - ちらす（`scatter`）: ならべるときの枠ごとに、決まった種から、位置を間隔の ±30%、大きさを 0.8〜1.2 倍、傾きを ±18° 散らす。
///   枠の行と列から値を決めるので、描くたびに変わらず、画面の大きさや向きが変わっても同じ行と列の枠は同じ散らし方のまま。
///   ならべるときの枠から間隔の 30% までしか動かさないので、地のどこでも同じ密度になる（iPhone・iPad・横向きで偏らない）。量 1 では枠どうしが少し重なる
/// - 一定の大きさで並べるので、iPad の広い画面では写真が増え、大きさは変わらない
nonisolated enum OshiPhotoDecorationLayout {
    /// 量 0 の枠の一辺（pt。丸の直径）。
    static let minDiameter: CGFloat = 32
    /// 量 1 の枠の一辺（pt）。ならべるときは、量 1 で、となりの枠との間隔も同じ（丸どうしが接する）。
    static let maxDiameter: CGFloat = 64
    /// 量 0 の、同じ行のとなりの枠との中心の間隔（pt）。
    static let maxSpacing: CGFloat = 128

    /// ちらすときの、枠の大きさの倍率の範囲。
    static let scatterScaleRange: ClosedRange<CGFloat> = 0.8...1.2
    /// ちらすときの、傾きの上限（度）。-18° から 18° のあいだで散らす。
    static let scatterMaxTilt: Double = 18
    /// ちらすときに、ならべるときの位置から縦横それぞれに動かす上限（となりの枠との間隔に対する割合）。
    static let scatterJitter: CGFloat = 0.3
    /// ちらし方の種。変えると、すべての人の飾りの散らし方が変わる。
    static let scatterSeed: UInt64 = 0x0517_C0DE_2026_0140

    /// いちばん大きい枠の一辺（pt。量 1 でちらしたときの最大）。写真を読む大きさに使う。
    static var maxSlotLength: CGFloat {
        maxDiameter * scatterScaleRange.upperBound
    }

    /// 地に置く写真 1 つ。`row`・`column` は並びの中の位置（0 行目は地の上の外に半分はみ出す。ちらすときは左の外の -1 列もある）。
    nonisolated struct Item: Equatable, Sendable {
        let row: Int
        let column: Int
        /// 地の座標の、形を収める正方形の枠（傾ける前）。
        let rect: CGRect
        /// 枠の中心を軸にした傾き（度。正は時計回り）。ならべるときは 0。
        let rotation: Double

        /// 傾けた枠がはみ出す範囲（地の座標）。
        var boundingRect: CGRect {
            let radians = rotation * .pi / 180
            let side = rect.width * (abs(cos(radians)) + abs(sin(radians)))
            return CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
        }
    }

    /// 量 `amount` の、ならべるときの枠の一辺（pt。丸の直径）。
    static func diameter(amount: Double) -> CGFloat {
        minDiameter + (maxDiameter - minDiameter) * clamped(amount)
    }

    /// 量 `amount` の、同じ行のとなりの枠との中心の間隔（pt）。行の間隔はこの √3/2 倍（となりの行の枠とも同じ間隔になる）。
    static func spacing(amount: Double) -> CGFloat {
        maxSpacing - (maxSpacing - maxDiameter) * clamped(amount)
    }

    /// 大きさ `size` の地に、並べ方 `arrangement` で置く写真。地に少しでもかかる写真を、上の行から左から順に返す。
    static func items(in size: CGSize, amount: Double, arrangement: OshiPhotoDecorationArrangement = .grid) -> [Item] {
        guard size.width > 0, size.height > 0 else {
            return []
        }
        let diameter = diameter(amount: amount)
        let spacing = spacing(amount: amount)
        let rowSpacing = spacing * sqrt(3) / 2
        let ground = CGRect(origin: .zero, size: size)
        // ちらすときは、ならべるときの位置から動いて地にかかる枠もあるので、1 列・1 行ずつ広く数える
        let reach: CGFloat = arrangement == .scatter ? spacing : 0
        let firstColumn = arrangement == .scatter ? -1 : 0
        var items: [Item] = []
        var row = 0
        // 0 行目は中心を地の上の外（行の間隔の半分）に置き、量 1 でも上の端まで埋める
        while CGFloat(row) * rowSpacing - rowSpacing / 2 - diameter / 2 - reach < size.height {
            let centerY = CGFloat(row) * rowSpacing - rowSpacing / 2
            // 奇数の行は間隔の半分だけ右にずらす。0 列目は中心を地の左の外に置き、量 1 でも左の端まで埋める
            let shift = row.isMultiple(of: 2) ? 0 : spacing / 2
            var column = firstColumn
            while CGFloat(column) * spacing - spacing / 2 + shift - diameter / 2 - reach < size.width {
                let center = CGPoint(x: CGFloat(column) * spacing - spacing / 2 + shift, y: centerY)
                let item = switch arrangement {
                case .grid:
                    Item(row: row, column: column, rect: square(center: center, side: diameter), rotation: 0)
                case .scatter:
                    scatteredItem(row: row, column: column, center: center, diameter: diameter, spacing: spacing)
                }
                if item.boundingRect.intersects(ground) {
                    items.append(item)
                }
                column += 1
            }
            row += 1
        }
        return items
    }

    /// ならべるときの位置 `center` の枠を、行と列から決まった値で散らす（`scatterJitter`・`scatterScaleRange`・`scatterMaxTilt`）。
    private static func scatteredItem(row: Int, column: Int, center: CGPoint, diameter: CGFloat, spacing: CGFloat) -> Item {
        let offsetX = (CGFloat(unitRandom(row: row, column: column, channel: 0)) * 2 - 1) * scatterJitter * spacing
        let offsetY = (CGFloat(unitRandom(row: row, column: column, channel: 1)) * 2 - 1) * scatterJitter * spacing
        let scale = scatterScaleRange.lowerBound
            + (scatterScaleRange.upperBound - scatterScaleRange.lowerBound) * CGFloat(unitRandom(row: row, column: column, channel: 2))
        let rotation = (unitRandom(row: row, column: column, channel: 3) * 2 - 1) * scatterMaxTilt
        return Item(
            row: row,
            column: column,
            rect: square(center: CGPoint(x: center.x + offsetX, y: center.y + offsetY), side: diameter * scale),
            rotation: rotation
        )
    }

    /// 行 `row`・列 `column`・使い道 `channel` で決まる 0 以上 1 未満の値。同じ入力なら、端末・起動によらず必ず同じ値（`Hasher` は起動ごとに変わるので使わない）。
    static func unitRandom(row: Int, column: Int, channel: UInt64) -> Double {
        var value = scatterSeed
            &+ UInt64(bitPattern: Int64(row)) &* 0x9E37_79B9_7F4A_7C15
            &+ UInt64(bitPattern: Int64(column)) &* 0xC2B2_AE3D_27D4_EB4F
            &+ channel &* 0x1656_67B1_9E37_79F9
        // SplitMix64 の仕上げで、近い入力からも散らばった値にする
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        value ^= value >> 31
        return Double(value >> 11) / Double(UInt64(1) << 53)
    }

    /// `row` 行 `column` 列の枠に置く推しの写真の番号（`count` 人を順にくり返す）。
    ///
    /// 斜めにずらして割り当て、推しが 3 人以上なら、となり合う枠（同じ行の左右と、上下の行の 2 つずつ）がどれも別の推しになる。
    /// 2 人なら同じ行の左右だけが別の推し、1 人ならすべて同じ推し。ちらすときも、ならべるときの行と列で割り当てる。
    static func photoIndex(row: Int, column: Int, count: Int) -> Int {
        guard count > 0 else {
            return 0
        }
        // 互い違いの並びを斜めの座標にすると、となりの枠との差が ±1・±2 になる
        let value = column - row / 2 - row
        return (value % count + count) % count
    }

    private static func square(center: CGPoint, side: CGFloat) -> CGRect {
        CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
    }

    private static func clamped(_ amount: Double) -> CGFloat {
        CGFloat(amount.isNaN ? 0 : min(max(amount, 0), 1))
    }
}

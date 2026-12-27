//
//  AppearancePreviewOverlay.swift
//  OshiCon
//

import SwiftUI

/// 見本の中の所（`AppearancePreviewRegion`）の範囲を、見本を置く側（`AppearancePreviewCarousel`）へ知らせる。
/// 地は見本そのものなので知らせない。ホームの見本は先頭のカードの範囲を知らせる（`AppearanceHomePreview`）。
/// 置いたステッカーの範囲は、まん中の見本（ホーム・予定の詳細）の地の層が知らせる（`StickerGroundLayer`。`\.reportsStickerRegion`）。
struct AppearancePreviewRegionKey: PreferenceKey {
    static var defaultValue: [AppearancePreviewRegion: Anchor<CGRect>] {
        [:]
    }

    static func reduce(value: inout [AppearancePreviewRegion: Anchor<CGRect>], nextValue: () -> [AppearancePreviewRegion: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, next in next }
    }
}

/// 着せ替えの画面の見本（まん中の 1 枚）の上に重ねるもの。見本の並び（`AppearancePreviewCarousel`）の上に、まん中の見本と同じ範囲で置く。
///
/// - 見本を押す面: 押した所（地・先頭のカード・置いたステッカー）を変えるタブを開く（`onSelect`。ステッカーは置く画面も開く）。見本の上では横のスワイプで見本を替えない
///   （替えるのは、見本の外側のスワイプと下の切り替え）。読み上げと UI テストには、この面を見本（`appearance.preview`）として見せる
/// - 今のタブが変える所を点線で囲み、その所の名前の札を添える（`AppearanceEditorTab.highlightedRegion`）
/// - Plus でない人には、上に「試着中」の札
/// - 見本にタブの設定が映らないとき（飾り × シェアのカードなど）は、見本を暗くして案内と「ホームで見る」を出す
struct AppearancePreviewOverlay: View {
    let kind: AppearancePreview.Kind
    let tab: AppearanceEditorTab
    /// まん中の見本の大きさ（pt）。並びのまん中に置く。
    let pageSize: CGSize
    /// まん中の見本の角の丸み（pt）。
    let pageCornerRadius: CGFloat
    /// 見本の中の所の範囲（`AppearancePreviewRegionKey`）。
    let regions: [AppearancePreviewRegion: Anchor<CGRect>]
    /// 見本のホームの先頭のカードの角の丸み（pt）。
    let featuredCardCornerRadius: CGFloat
    /// 推しの帯で選んでいる推しの名前（「すべて」なら nil）。札の文に使う。
    let editingOshiName: String?
    /// 見本に映しているステッカーが推しの置き方なら、その推しの名前（共通の置き方なら nil）。ステッカーの札の文に使う。
    var stickerOwnerName: String?
    /// Plus でない人の試着か（「試着中」の札を出す）。
    let isTryingOn: Bool
    /// 見本の読み上げの値（映しているもの）。
    let accessibilityValue: String
    /// 見本の所を押したとき。
    let onSelect: (AppearancePreviewRegion) -> Void
    /// 案内の「ホームで見る」を押したとき。
    let onShowHome: () -> Void

    @Environment(\.appTheme) private var theme

    /// 点線を、見本の縁からどれだけ内側（先頭のカードは外側）に引くか（pt）。
    private static let outlineInset: CGFloat = 4
    /// 見本に触れてから離すまでに、これより動かさなければ押したことにする（pt）。
    private static let tapSlop: CGFloat = 10
    /// 置いたステッカーを囲む点線の角の丸み（pt）。
    private static let stickerOutlineCornerRadius: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            let page = CGRect(
                x: (proxy.size.width - pageSize.width) / 2,
                y: (proxy.size.height - pageSize.height) / 2,
                width: pageSize.width,
                height: pageSize.height
            )
            // 先頭のカードは、ホームの見本を映しているときだけ（となりにのぞくホームの見本のカードは押せない）
            let featuredCard = kind == .home ? regions[.featuredCard].map { proxy[$0].intersection(page) } : nil
            // 置いたステッカーは、ホームと予定の詳細の見本だけ（シェアのカードには載せない）。見本の外にはみ出した分は数えない
            let stickers = kind == .share ? nil : regions[.stickers].map { proxy[$0].intersection(page) }.flatMap { $0.isEmpty ? nil : $0 }
            let notice = tab.notice(for: kind)
            ZStack(alignment: .topLeading) {
                tapSurface(page: page, featuredCard: featuredCard, stickers: stickers)
                if notice == nil, let region = tab.highlightedRegion,
                   let outline = outlineFrame(of: region, page: page, featuredCard: featuredCard, stickers: stickers) {
                    highlight(outline, region: region)
                }
                if isTryingOn {
                    AppearanceTryOnTag()
                        .frame(width: page.width)
                        // 見本の上の、ステータスバーの分の余白に置く
                        .offset(x: page.minX, y: page.minY + 3)
                        .allowsHitTesting(false)
                }
                if let notice {
                    AppearanceUnsupportedNoticeView(notice: notice, tab: tab, cornerRadius: pageCornerRadius, onShowHome: onShowHome)
                        .frame(width: page.width, height: page.height)
                        .offset(x: page.minX, y: page.minY)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
    }

    // MARK: - 見本を押す面

    /// 見本を押す面。押した所（先頭のカード・置いたステッカー・地）を変えるタブを開く。横に指を動かしても、見本の並びを送らない。
    private func tapSurface(page: CGRect, featuredCard: CGRect?, stickers: CGRect?) -> some View {
        let shape = RoundedRectangle(cornerRadius: pageCornerRadius)
        return Color.clear
            .contentShape(shape)
            .frame(width: page.width, height: page.height)
            // 見本の上の横のスワイプは、見本の並び（下のスクロール）にも、iOS 26 の画面のどこからでも戻る操作にも渡さない。
            // 押したかを見極めてから指を取ると、その間に戻る操作が始まるので、触れたときから指を取り、ほとんど動かさずに離したら押したことにする
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        guard hypot(value.translation.width, value.translation.height) <= Self.tapSlop else {
                            return
                        }
                        let point = CGPoint(x: value.startLocation.x + page.minX, y: value.startLocation.y + page.minY)
                        onSelect(AppearancePreviewRegion.region(at: point, featuredCard: featuredCard, stickers: stickers))
                    }
            )
            .offset(x: page.minX, y: page.minY)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: kind.accessibilityLabel()))
            .accessibilityValue(Text(verbatim: accessibilityValue))
            .accessibilityHint(Text("選んだ写真と設定を、その場で見本に映します"))
            // 見本の所を押してタブを開く操作は、読み上げでは見本の操作にする
            .accessibilityAction(named: Text("背景を変える")) {
                onSelect(.ground)
            }
            .accessibilityActions {
                if kind == .home {
                    Button("カードを変える") {
                        onSelect(.featuredCard)
                    }
                }
                // ステッカーはホームと予定の詳細に置ける（シェアのカードには載せない）
                if kind != .share {
                    Button("ステッカーを置く") {
                        onSelect(.stickers)
                    }
                }
            }
            .accessibilityIdentifier("appearance.preview")
    }

    // MARK: - 点線と札

    /// 点線で囲む範囲。地は見本の縁の少し内側、先頭のカードと置いたステッカーはその少し外側（見本の中に収める）。
    /// 先頭のカード・置いたステッカーが見本に無ければ nil。
    private func outlineFrame(of region: AppearancePreviewRegion, page: CGRect, featuredCard: CGRect?, stickers: CGRect?) -> CGRect? {
        switch region {
        case .ground:
            page.insetBy(dx: Self.outlineInset, dy: Self.outlineInset)
        case .featuredCard:
            featuredCard.flatMap { $0.isEmpty ? nil : $0.insetBy(dx: -Self.outlineInset, dy: -Self.outlineInset) }
        case .stickers:
            stickers.map { $0.insetBy(dx: -Self.outlineInset, dy: -Self.outlineInset).intersection(page) }
        }
    }

    private func highlight(_ frame: CGRect, region: AppearancePreviewRegion) -> some View {
        let radius = switch region {
        case .ground:
            max(pageCornerRadius - Self.outlineInset, 0)
        case .featuredCard:
            featuredCardCornerRadius + Self.outlineInset
        case .stickers:
            Self.stickerOutlineCornerRadius
        }
        let shape = RoundedRectangle(cornerRadius: radius)
        return shape
            // 写真の上でも見分けられるよう、点線の下に暗い縁を敷く
            .stroke(.black.opacity(0.28), lineWidth: 4)
            .overlay {
                shape.stroke(theme.palette.brand.color, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
            .overlay(alignment: .bottom) {
                AppearanceRegionTag(region: region, tab: tab, editingOshiName: editingOshiName, stickerOwnerName: stickerOwnerName)
                    .padding(.horizontal, 6)
                    // 地は見本の下の端の内側、先頭のカードはカードの下の端の線の上に置く
                    .alignmentGuide(.bottom) { dimension in
                        region == .ground ? dimension[.bottom] + 10 : dimension[VerticalAlignment.center]
                    }
            }
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// 見本の中の点線に添える札（`ミナトの背景`・`共通の背景`・`飾り`・`先頭のカード`・`ミナトのステッカー`・`共通のステッカー`）。
private struct AppearanceRegionTag: View {
    let region: AppearancePreviewRegion
    let tab: AppearanceEditorTab
    let editingOshiName: String?
    /// 見本に映しているステッカーの持ち主の推し（共通の置き方なら nil）。推しを選んでいても、その推しの置き方が無ければ共通のステッカーが映る。
    let stickerOwnerName: String?

    @Environment(\.appTheme) private var theme

    var body: some View {
        // 見本が小さくて名前が収まらないとき（大きな文字の設定など）は、記号だけにする
        ViewThatFits(in: .horizontal) {
            tag(showsTitle: true)
            tag(showsTitle: false)
        }
        // 縮めた見本の上に置くので、大きくしすぎない
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func tag(showsTitle: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: tab.systemImage)
            if showsTitle {
                title
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .font(theme.typography.text(.caption2, weight: .bold))
        .foregroundStyle(theme.palette.onBrand.color)
        .padding(.horizontal, 9)
        .frame(minHeight: 22)
        .background(theme.palette.brand.color, in: Capsule())
    }

    private var title: Text {
        switch (region, tab) {
        case (.featuredCard, _):
            Text("先頭のカード")
        case (.stickers, _):
            if let stickerOwnerName {
                Text("\(stickerOwnerName)のステッカー")
            } else {
                Text("共通のステッカー")
            }
        case (.ground, .decoration):
            Text("飾り")
        case (.ground, _):
            if let editingOshiName {
                Text("\(editingOshiName)の背景")
            } else {
                Text("共通の背景")
            }
        }
    }
}

/// Plus でない人の見本に添える「試着中」の札。
struct AppearanceTryOnTag: View {
    @Environment(\.appTheme) private var theme

    var body: some View {
        Label("試着中", systemImage: "arrow.clockwise")
            .font(theme.typography.text(.caption2, weight: .bold))
            .lineLimit(1)
            .foregroundStyle(theme.palette.onBrand.color)
            .padding(.horizontal, 9)
            .frame(minHeight: 22)
            .background(theme.palette.brand.color, in: Capsule())
            // 縮めた見本の上に置くので、大きくしすぎない
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            // 見本の読み上げの値で伝える
            .accessibilityHidden(true)
            .accessibilityIdentifier("appearance.tryOnTag")
    }
}

/// 見本にタブの設定が映らないときに、見本の上に出す案内（記号・見出し・理由と「ホームで見る」）。
///
/// 見本を暗い幕で覆い、白い文字で出す（幕の濃さは、見本が真っ白でも文字が 4.5:1 以上になる濃さ）。
/// 見本が小さいとき（大きな文字の設定・トレーを引き上げたときなど）は、理由を外し、それでも収まらなければ見出しも外して「ホームで見る」だけにする。
/// 「ホームで見る」も幅に収まらなければ記号だけにし、名前は読み上げで伝える。
private struct AppearanceUnsupportedNoticeView: View {
    let notice: AppearanceUnsupportedNotice
    let tab: AppearanceEditorTab
    let cornerRadius: CGFloat
    let onShowHome: () -> Void

    @Environment(\.appTheme) private var theme

    /// 幕の不透明度。見本が真っ白でも、白い文字が 4.5:1 以上になる濃さ。
    static let scrimOpacity = 0.66

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        ViewThatFits(in: .vertical) {
            content(showsTitle: true, showsReason: true)
            content(showsTitle: true, showsReason: false)
            content(showsTitle: false, showsReason: false)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(Self.scrimOpacity), in: shape)
        .contentShape(shape)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func content(showsTitle: Bool, showsReason: Bool) -> some View {
        VStack(spacing: 10) {
            if showsTitle {
                VStack(spacing: 6) {
                    Image(systemName: tab.systemImage)
                        .font(.title3)
                        .foregroundStyle(.white)
                        .accessibilityHidden(true)
                    title
                        .font(theme.typography.text(.footnote, weight: .bold))
                    if showsReason {
                        reason
                            .font(theme.typography.text(.caption))
                            .opacity(0.9)
                    }
                }
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("appearance.preview.notice")
            }
            Button(action: onShowHome) {
                // 見本が細くて収まらないときは余白を詰め、それでも収まらなければ（トレーを引き上げたときなど）記号だけにする
                ViewThatFits(in: .horizontal) {
                    showHomeTitle
                        .padding(.horizontal, 16)
                    showHomeTitle
                        .padding(.horizontal, 8)
                    Image(systemName: AppearancePreview.Kind.home.systemImage)
                        .padding(.horizontal, 14)
                }
                .font(theme.typography.text(.footnote, weight: .bold))
                .foregroundStyle(theme.palette.onBrand.color)
                .frame(minHeight: 38)
                .background(theme.palette.brand.color, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .frame(minHeight: 44)
            .accessibilityLabel("ホームで見る")
            .accessibilityIdentifier("appearance.preview.showHome")
        }
    }

    private var showHomeTitle: some View {
        Text("ホームで見る")
            .lineLimit(1)
            .fixedSize()
    }

    private var title: Text {
        switch notice {
        case .stickerOnShare:
            Text("ステッカーはシェアのカードに映りません")
        case .decorationOnShare:
            Text("飾りはシェアのカードに映りません")
        case .cardOnEventDetail:
            Text("カードの見た目は予定の詳細に映りません")
        case .cardOnShare:
            Text("カードの見た目はシェアのカードに映りません")
        }
    }

    private var reason: Text {
        switch notice {
        case .stickerOnShare:
            Text("シェアのカードには、ステッカーを載せません")
        case .decorationOnShare:
            Text("シェアのカードの地には、背景の写真だけを使います")
        case .cardOnEventDetail, .cardOnShare:
            Text("カードの見た目が変わるのは、ホームだけです")
        }
    }
}

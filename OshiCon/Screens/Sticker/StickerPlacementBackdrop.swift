//
//  StickerPlacementBackdrop.swift
//  OshiCon
//

import SwiftUI

/// 置く画面で、ステッカーの後ろに描く行き先の画面の地（ステッカーを除く着せ替え）と、薄く出す中身（カード）。
///
/// - 地は実際の画面と同じ部品（ホームは `AppearanceScreenBackground`、予定の詳細は `AppearanceDetailBackground`）で、画面いっぱいに描く
/// - 中身は実際の画面の部品で組み、薄く出す（`showsContent` が false なら出さない）。ステッカーがカードの後ろに隠れる所が分かるようにする
/// - 予定の詳細では、中身のカードの下端（`onCardBottomChange`）を知らせ、地が見える所を置く画面が点線で示す
///
/// 押せず、読み上げない。
struct StickerPlacementBackdrop: View {
    /// 中身を出すときの不透明度。
    static let contentOpacity = 0.4

    let screen: StickerScreen
    /// 地に描くもの（ステッカーを除く）。
    let rendering: AppearanceRendering
    /// 飾りに使う推し（並びの順）。
    let oshis: [Oshi]
    /// 中身に出すホーム（行き先の推しで絞り込んだもの）。
    let content: HomeContent
    let showsContent: Bool
    /// 画面の安全領域（地は安全領域の外まで描き、中身は安全領域の中に並べる）。
    let safeAreaInsets: EdgeInsets
    /// 予定の詳細の中身のカードの下端（画面の座標）が変わったとき。
    var onCardBottomChange: (CGFloat) -> Void = { _ in }

    @Environment(AppearanceStore.self) private var store
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var headerPosition = AppearanceDetailHeaderPosition()

    /// ホームの中身の上に空ける高さ（pt）。安全領域の上に、ナビゲーションバーの分を足す。
    private static let homeNavigationBarHeight: CGFloat = 60

    var body: some View {
        ZStack(alignment: .top) {
            switch screen {
            case .home:
                AppearanceScreenBackground(rendering: rendering, oshis: oshis, photos: store.photos)
                if showsContent {
                    homeContent
                        .opacity(Self.contentOpacity)
                }
            case .eventDetail:
                AppearanceDetailBackground(rendering: rendering, oshis: oshis, photos: store.photos, header: headerPosition)
                if showsContent {
                    detailContent
                        .opacity(Self.contentOpacity)
                }
            }
        }
        .environment(\.isOverAppearancePhoto, rendering.drawsPhotosOnGround)
        .onChange(of: detailLayout, initial: true) { _, layout in
            headerPosition.update(groundTop: layout.fadeStart)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 予定の詳細の上の写真の高さと、中身のカードの重ね方（予定の詳細の画面と同じ）。
    private var detailLayout: EventDetailHeaderLayout {
        .layout(isVerticallyCompact: verticalSizeClass == .compact)
    }

    private var homeContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            if !content.oshis.isEmpty {
                OshiFilterBar(oshis: content.oshis, labels: content.labels, selection: .constant(content.filter))
            }
            if let featured = content.featured {
                FeaturedEventCard(item: featured)
            }
            HomeSection(title: "これからの予定") {
                ForEach(Array(AppearancePreview.rows(of: content).enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Divider()
                            .padding(.leading, 68)
                    }
                    HomeEventRow(item: item)
                }
            }
        }
        .padding(.horizontal)
        .padding(.top, safeAreaInsets.top + Self.homeNavigationBarHeight)
        .padding(.leading, safeAreaInsets.leading)
        .padding(.trailing, safeAreaInsets.trailing)
        // ホームと同じく、広い画面でも読みやすい幅に収める
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder private var detailContent: some View {
        let item = AppearancePreview.featuredItem(of: content)
        ZStack(alignment: .top) {
            EventDetailFadeBacking(layout: detailLayout)
                .frame(maxWidth: 720)
            StickerPlacementDetailHeader(oshi: item?.oshi, color: item?.color ?? .black)
                .frame(height: detailLayout.photoHeight)
                .eventDetailPhotoFade(detailLayout)
                .clipped()
            if let item {
                EventDetailCard(
                    detail: EventDetailContent(
                        event: item.event,
                        oshi: item.oshi,
                        now: .now,
                        calendar: .autoupdatingCurrent,
                        locale: item.locale
                    )
                )
                .frame(maxWidth: 720)
                .padding(.horizontal, max(safeAreaInsets.leading, safeAreaInsets.trailing))
                .padding(.top, detailLayout.contentTop)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .global).maxY
                } action: { bottom in
                    onCardBottomChange(bottom)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// 置く画面の予定の詳細の上に出す推しの写真。写真が無い・読めないときはテーマの模様。
private struct StickerPlacementDetailHeader: View {
    let oshi: Oshi?
    let color: OshiColor

    @Environment(\.displayScale) private var displayScale
    @State private var photo: Image?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ThemePhotoPlaceholder(color: color)
                if let photo {
                    photo
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                }
            }
            .task(id: oshi?.photoFileName) {
                photo = nil
                guard let fileName = oshi?.photoFileName else {
                    return
                }
                let pixels = Int((max(proxy.size.width, proxy.size.height) * displayScale).rounded(.up))
                let image = await OshiPhotoLibrary.shared.loadImage(fileName: fileName, maxPixelLength: pixels)
                photo = image.map { Image(decorative: $0, scale: 1) }
            }
        }
        .accessibilityHidden(true)
    }
}

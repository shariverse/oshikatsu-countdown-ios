//
//  StickerGroundLayer.swift
//  OshiCon
//

import SwiftUI

extension EnvironmentValues {
    /// ステッカーの画像の置き場所（`AppearanceStore.stickers`）。アプリの入口が入れる。メモリ上のストアでは一時ディレクトリ。
    @Entry var stickerLibrary = StickerLibrary.shared
    /// 置いたステッカーを囲む範囲を、着せ替えの画面の見本の所（`AppearancePreviewRegionKey` の `.stickers`）として知らせるか。
    /// 着せ替えの画面の見本の並び（`AppearancePreviewStage`）が、まん中の見本にだけ入れる。
    @Entry var reportsStickerRegion = false
}

/// 置いたステッカーの、白いふちと影の決まり。
nonisolated enum StickerShadowStyle {
    /// 影の不透明度。暗い地では見えにくいので、ダークでは濃くする。
    static func opacity(isDark: Bool) -> Double {
        isDark ? 0.55 : 0.28
    }

    /// 影のぼかしの半径（pt）。ステッカーの長い辺 `side` に合わせる。
    static func radius(side: CGFloat) -> CGFloat {
        max(side * 0.025, 1)
    }

    /// 影を下にずらす量（pt）。
    static func offsetY(side: CGFloat) -> CGFloat {
        max(side * 0.015, 0.5)
    }
}

/// 置いたステッカー 1 枚の画像。長い辺 `side` の正方形に、縦横比のまま収めて描く。白いふちは描くときに付ける（`StickerImageCache`）。
/// 読む前と読めないときは何も描かない。読み上げない。
struct StickerImageView: View {
    let fileName: String
    let hasOutline: Bool
    let hasShadow: Bool
    /// 長い辺の長さ（pt）。
    let side: CGFloat

    @Environment(\.stickerLibrary) private var library
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    /// 読んだ画像。ふち・大きさを変えても、新しい画像を読むまでは前の画像のまま（ちらつかないように）。
    @State private var image: CGImage?

    nonisolated private struct LoadRequest: Equatable, Sendable {
        let directory: URL
        let fileName: String
        let hasOutline: Bool
        let pixelLength: Int
    }

    var body: some View {
        let request = LoadRequest(
            directory: library.directory,
            fileName: fileName,
            hasOutline: hasOutline,
            pixelLength: StickerImageCache.pixelLength(side: side, displayScale: displayScale)
        )
        ZStack {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .shadow(
                        color: .black.opacity(hasShadow ? StickerShadowStyle.opacity(isDark: colorScheme == .dark) : 0),
                        radius: StickerShadowStyle.radius(side: side),
                        y: StickerShadowStyle.offsetY(side: side)
                    )
            }
        }
        .frame(width: side, height: side)
        .task(id: request) {
            let loaded = await StickerImageCache.shared.image(
                fileName: request.fileName,
                hasOutline: request.hasOutline,
                pixelLength: request.pixelLength,
                library: library
            )
            guard !Task.isCancelled else {
                return
            }
            image = loaded
        }
        .accessibilityHidden(true)
    }
}

/// 地に置いたステッカー（Plus の着せ替え）。背景の写真と同じ縦長の枠（`AppearanceBackgroundLayout.photoFrame`）に対する割合の位置・大きさ・傾きで、
/// 並びの順に重ねて描く（後ろほど手前）。iPad・横向きでは、写真と一緒に中央に寄せる。地は描かない（透明）。
///
/// ホームと予定の詳細の地（`AppearanceScreenBackground`・`AppearanceDetailBackground`）の、飾りの上・上の端の覆いの下に重ねる。
/// 読み上げ・押せる範囲を変えない。
struct StickerGroundLayer: View {
    let stickers: [PlacedSticker]

    @Environment(\.reportsStickerRegion) private var reportsRegion

    var body: some View {
        GeometryReader { proxy in
            let frame = AppearanceBackgroundLayout(containerSize: proxy.size).photoFrame
            ZStack(alignment: .topLeading) {
                // 着せ替えの画面の見本では、置いたステッカーを囲む範囲を知らせる（押すと置く画面を開き、ステッカーのタブでは点線で囲む）
                if reportsRegion, let region = PlacedSticker.bounds(of: stickers, in: frame) {
                    Color.clear
                        .frame(width: region.width, height: region.height)
                        .anchorPreference(key: AppearancePreviewRegionKey.self, value: .bounds) { [.stickers: $0] }
                        .position(x: region.midX, y: region.midY)
                }
                ForEach(stickers) { sticker in
                    StickerImageView(
                        fileName: sticker.fileName,
                        hasOutline: sticker.hasOutline,
                        hasShadow: sticker.hasShadow,
                        side: sticker.side(in: frame)
                    )
                    .rotationEffect(.degrees(sticker.rotation))
                    .position(sticker.center(in: frame))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

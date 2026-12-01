//
//  AppearanceDetailBackground.swift
//  OshiCon
//

import Observation
import SwiftUI

/// 予定の詳細で、着せ替えの地を敷き始める所（地の座標。上から何 pt か）。上の写真が地へ溶け始める所（`EventDetailHeaderLayout.fadeStart`）で、
/// 中身のカードの外（iPad・横向きの左右）では、そこから下の写真が透けていき、下に敷いた着せ替えの地へつながる。スクロールで上の写真が動いたら、詳細の画面が書き換える。
///
/// 詳細の画面の本体はこの値を読まないので、スクロールで描き直すのは地（`AppearanceDetailBackground`）だけ。
@Observable
final class AppearanceDetailHeaderPosition {
    /// 着せ替えの地を敷き始める所。上の写真のその所が画面の上に隠れたら 0。
    private(set) var groundTop: CGFloat

    init(groundTop: CGFloat = 0) {
        self.groundTop = groundTop
    }

    /// 上の写真が溶け始める所 `groundTop`（地の座標）を受け取る。上に隠れた分は 0 にし、変わったときだけ書く（同じ値で地を描き直さない）。
    func update(groundTop newValue: CGFloat) {
        let clamped = max(newValue, 0)
        if clamped != groundTop {
            groundTop = clamped
        }
    }
}

/// 着せ替えで描くもの（`AppearanceRendering`）に合わせた予定の詳細の地。
///
/// - 標準: 今までどおりカードの地の色（`palette.surface`）だけ
/// - 背景の写真: 暗幕とぼかしを掛けた写真（`AppearanceBackgroundPhotoView`）を、上の写真が溶け始める所（`header`）より下にだけ敷く
/// - 飾り: 推しの丸い写真の飾り（`OshiPhotoDecorationLayer`）を、上の写真が溶け始める所より下にだけ重ねる（背景の写真があればその上）
/// - ステッカー: 置いたステッカー（`StickerGroundLayer`）を、上の写真が溶け始める所より下にだけ重ねる（飾りの上）。位置は画面全体の縦長の枠に対する割合
///
/// 上の写真の下のほうは透けていくので、中身のカードの外では、写真は溶ける所でこの地（標準ではカードの地の色、着せ替えでは背景の写真と飾り）へつながる。
/// カードの幅の中は、写真の下にカードの地の色の板（`EventDetailFadeBacking`）があるので、写真はカードの地の色へ溶ける。
///
/// 読み上げ・押せる範囲を変えない。
struct AppearanceDetailBackground: View {
    let rendering: AppearanceRendering
    /// 飾りに使う推し（並びの順）。
    let oshis: [Oshi]
    /// 背景の写真の置き場所（`AppearanceStore.photos`）。
    let photos: OshiPhotoLibrary
    let header: AppearanceDetailHeaderPosition

    @Environment(\.appTheme) private var theme

    var body: some View {
        ZStack {
            theme.palette.surface.color
            // 標準のときは上の写真の位置を読まない（スクロールで描き直さない）
            if !rendering.isStandard {
                dressed(excludedTopHeight: header.groundTop)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    @ViewBuilder private func dressed(excludedTopHeight: CGFloat) -> some View {
        if let photo = rendering.backgroundPhoto {
            AppearanceBackgroundPhotoView(
                photo: photo,
                photos: photos,
                isDecorated: rendering.showsOshiPhotoDecoration,
                excludedTopHeight: excludedTopHeight
            )
        }
        if let decoration = rendering.decoration {
            OshiPhotoDecorationLayer(oshis: oshis, style: decoration)
                .mask(alignment: .topLeading) {
                    AppearanceDetailGroundMask(excludedTopHeight: excludedTopHeight)
                }
        }
        if !rendering.stickers.isEmpty {
            StickerGroundLayer(stickers: rendering.stickers)
                .mask(alignment: .topLeading) {
                    AppearanceDetailGroundMask(excludedTopHeight: excludedTopHeight)
                }
        }
    }
}

/// 予定の詳細の地のうち、上の写真が溶け始める所（`excludedTopHeight`）より下だけを見せるマスク。
private struct AppearanceDetailGroundMask: View {
    let excludedTopHeight: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let visible = AppearanceBackgroundLayout.visibleRect(containerSize: proxy.size, excludedTopHeight: excludedTopHeight)
            Rectangle()
                .frame(width: visible.width, height: visible.height)
                .offset(y: visible.minY)
        }
    }
}

#Preview("背景の写真と飾り（上の写真が溶け始める所まで空ける）") {
    AppearanceDetailBackground(
        rendering: AppearanceRendering(
            backgroundPhoto: .init(fileName: "00000000-0000-0000-0000-000000000001.jpg", style: .default),
            decoration: .default
        ),
        oshis: [Oshi(name: "ミナト", color: .navy)],
        photos: OshiPhotoLibrary(directory: FileManager.default.temporaryDirectory),
        header: AppearanceDetailHeaderPosition(groundTop: EventDetailHeaderLayout.regular.fadeStart)
    )
    .ignoresSafeArea()
}

#Preview("飾りだけ（ダーク）") {
    AppearanceDetailBackground(
        rendering: AppearanceRendering(backgroundPhoto: nil, decoration: .default),
        oshis: [Oshi(name: "ミナト", color: .navy)],
        photos: .shared,
        header: AppearanceDetailHeaderPosition(groundTop: EventDetailHeaderLayout.regular.fadeStart)
    )
    .ignoresSafeArea()
    .preferredColorScheme(.dark)
}

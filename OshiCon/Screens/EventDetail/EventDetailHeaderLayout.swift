//
//  EventDetailHeaderLayout.swift
//  OshiCon
//

import SwiftUI

/// 予定の詳細の上の写真（推しの写真か、テーマの模様）と、その下の中身のカードの並べ方。
/// 予定の詳細の画面（`EventDetailScreen`）と、着せ替えの見本の予定の詳細（`AppearanceDetailPreview`）で同じ値を使う。
///
/// 写真は、見えている部分（中身のカードの上端まで）の下半分で、下の地へグラデーションで溶かす（1.4.0 のデザインの「案 A2 · 予定の詳細」）。
/// 溶けきるのは中身のカードの上端なので、カードの上の文字の後ろはいつもカードの地の色のまま（写真の色で読みにくくならない）。
nonisolated struct EventDetailHeaderLayout: Equatable, Sendable {
    /// 上の写真の高さ（pt）。
    let photoHeight: CGFloat

    /// ふつうの画面での上の写真の高さ。
    static let regular = EventDetailHeaderLayout(photoHeight: 300)
    /// 横向きの iPhone（縦が狭い）では、写真で画面が埋まらないよう低くする。
    static let compact = EventDetailHeaderLayout(photoHeight: 140)

    /// 中身のカードを上の写真に重ねる高さ（pt）。
    static let contentOverlap: CGFloat = 28
    /// 写真の見えている部分のうち、下から地へ溶かす割合。
    static let fadeFraction: CGFloat = 0.5

    /// 縦が狭い（`verticalSizeClass == .compact`）かで選ぶ。
    static func layout(isVerticallyCompact: Bool) -> Self {
        isVerticallyCompact ? .compact : .regular
    }

    /// 中身のカードの上端（写真の上端から。pt）。写真はここで地に溶けきる。
    var contentTop: CGFloat {
        max(photoHeight - Self.contentOverlap, 0)
    }

    /// 写真が地へ溶け始める所（写真の上端から。pt）。着せ替えの地（背景の写真・飾り）は、ここから下に敷く。
    var fadeStart: CGFloat {
        contentTop * (1 - Self.fadeFraction)
    }

    /// 写真に掛ける不透明度のグラデーション（写真の上端が 0、下端が 1）。溶け始める所まで不透明、中身のカードの上端から下は透明。
    var fadeStops: [Gradient.Stop] {
        guard photoHeight > 0 else {
            return [.init(color: .clear, location: 0)]
        }
        return [
            .init(color: .black, location: 0),
            .init(color: .black, location: fadeStart / photoHeight),
            .init(color: .clear, location: contentTop / photoHeight)
        ]
    }
}

/// 中身のカードの地を、上の写真が溶け始める所まで上へのばす板。写真の下に、カードと同じ幅で敷く。
///
/// カードの幅の中では、写真はこの板（カードの地の色）へ溶けるので、写真とカードの境目が見えない。
/// Plus の着せ替えで背景の写真・飾りを敷いていても、それが写真とカードのあいだに透けない（カードの外の iPad・横向きの左右では、写真は着せ替えの地へ溶ける）。
/// 板の上端は不透明な写真の下に隠れ、下端はカードの下に隠れる。
struct EventDetailFadeBacking: View {
    let layout: EventDetailHeaderLayout

    @Environment(\.appTheme) private var theme

    var body: some View {
        theme.palette.surface.color
            .frame(height: layout.photoHeight - layout.fadeStart)
            .padding(.top, layout.fadeStart)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

extension View {
    /// 予定の詳細の上の写真の下のほうを、下の地へ溶かす（`EventDetailHeaderLayout.fadeStops`）。高さ `layout.photoHeight` に置いた写真に掛ける。
    /// 透けた所には、カードの幅の中ではカードの地の色の板（`EventDetailFadeBacking`）、その外では画面の地（Plus の着せ替えでは背景の写真と飾り）が見える。
    func eventDetailPhotoFade(_ layout: EventDetailHeaderLayout) -> some View {
        mask {
            LinearGradient(stops: layout.fadeStops, startPoint: .top, endPoint: .bottom)
        }
    }
}

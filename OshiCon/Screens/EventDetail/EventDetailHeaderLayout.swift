//
//  EventDetailHeaderLayout.swift
//  OshiCon
//

import CoreGraphics

/// 予定の詳細の上の写真（推しの写真か、テーマの模様）と、その下の中身のカードの並べ方。
/// 予定の詳細の画面（`EventDetailScreen`）と、着せ替えの見本の予定の詳細（`AppearanceDetailPreview`）で同じ値を使う。
nonisolated struct EventDetailHeaderLayout: Equatable, Sendable {
    /// 上の写真の高さ（pt）。
    let photoHeight: CGFloat

    /// ふつうの画面での上の写真の高さ。
    static let regular = EventDetailHeaderLayout(photoHeight: 300)
    /// 横向きの iPhone（縦が狭い）では、写真で画面が埋まらないよう低くする。
    static let compact = EventDetailHeaderLayout(photoHeight: 140)

    /// 中身のカードを上の写真に重ねる高さ（pt）。
    static let contentOverlap: CGFloat = 28

    /// 縦が狭い（`verticalSizeClass == .compact`）かで選ぶ。
    static func layout(isVerticallyCompact: Bool) -> Self {
        isVerticallyCompact ? .compact : .regular
    }

    /// 中身のカードの上端（写真の上端から。pt）。
    var contentTop: CGFloat {
        max(photoHeight - Self.contentOverlap, 0)
    }
}

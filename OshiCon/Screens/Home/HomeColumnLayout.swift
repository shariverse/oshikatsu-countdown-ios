//
//  HomeColumnLayout.swift
//  OshiCon
//

import SwiftUI

/// ホームの中身を並べる列。広い画面でも読みやすいよう、幅 `maxWidth` までの列を真ん中に置き、列の内側の左右に `margin` を空ける。
/// ホーム（`HomeScreen`）と、着せ替えの見本のホーム（`AppearanceHomePreview`）で同じ値を使う。
///
/// 推しの絞り込みの帯（`OshiFilterBar`）だけは列の外に置き、置いた所の幅いっぱいまで左右にスクロールさせる（列の余白で途切れさせない）。
/// 帯のはじめの位置（いちばん左のカプセル）と、スクロールしきったときのいちばん右のカプセルは、`contentInset(containerWidth:)` で列の中身の端にそろえる。
nonisolated struct HomeColumnLayout: Equatable, Sendable {
    /// 列の幅の上限（左右の余白を含む。pt）。
    var maxWidth: CGFloat = 720
    /// 列の内側の左右の余白（pt）。
    var margin: CGFloat = 16

    /// ホームの列。
    static let home = HomeColumnLayout()

    /// 幅 `containerWidth` の所に列を置いたときの、その所の左右の端から列の中身までの幅（pt。左右で同じ）。
    /// 列より狭ければ余白だけ、列より広ければ列の外の幅の半分を足す。
    func contentInset(containerWidth: CGFloat) -> CGFloat {
        guard containerWidth.isFinite, containerWidth > maxWidth else {
            return margin
        }
        return (containerWidth - maxWidth) / 2 + margin
    }
}

extension View {
    /// ホームの中身を列（`HomeColumnLayout`）に収める。左右の余白を付け、幅の上限の列を真ん中に置く。
    func homeColumn(_ layout: HomeColumnLayout = .home) -> some View {
        padding(.horizontal, layout.margin)
            .frame(maxWidth: layout.maxWidth)
            .frame(maxWidth: .infinity)
    }
}

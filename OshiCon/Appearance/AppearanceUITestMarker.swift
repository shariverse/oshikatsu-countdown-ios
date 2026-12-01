//
//  AppearanceUITestMarker.swift
//  OshiCon
//

import SwiftUI

/// ホームと予定の詳細の地に描いている着せ替え（`AppearanceRendering`）を、UI テストから読む口。
///
/// 地（`AppearanceScreenBackground`・`AppearanceDetailBackground`）は読み上げから外しているので、UI テストからは見えない。
/// メモリ上のストア（`-useInMemoryStore`。UI テストとスクリーンショット）のときだけ、1pt の透明な要素に描いているものを値として置く。
/// 端末のストアで動くアプリでは置かない（読み上げ・押せる範囲・並びを変えない）。
nonisolated enum AppearanceUITestMarker {
    /// ホームの地の口の identifier。
    static let homeIdentifier = "home.appearance"
    /// 予定の詳細の地の口の identifier。
    static let eventDetailIdentifier = "eventDetail.appearance"

    /// 描いているものを表す値（訳さない）。標準なら `standard`、着せ替えなら背景の写真（共通は `photo`、推しごとは `oshiPhoto`）と
    /// 飾り（`decoration:<形>:<並べ方>`。形と並べ方は生の値。例 `decoration:heart:scatter`）と、置いたステッカーの枚数（`stickers:<枚数>`）を `,` でつなぐ。
    /// `includesCard` が true（ホーム）なら、カードの見た目（ガラスは `cardGlass`、推しの写真は `cardPhoto`）と、一覧のカードを透かすか（`listGlass`）も足す。
    /// 暗幕とぼかしの濃さ・透け具合は見本の読み上げの値（`AppearancePreview.accessibilityValue(of:locale:)`）で確かめる。
    static func value(of rendering: AppearanceRendering, includesCard: Bool = false) -> String {
        var parts: [String] = []
        if let photo = rendering.backgroundPhoto {
            parts.append(photo.isOshiBackground ? "oshiPhoto" : "photo")
        }
        if let decoration = rendering.decoration {
            parts.append("decoration:\(decoration.shape.rawValue):\(decoration.arrangement.rawValue)")
        }
        if !rendering.stickers.isEmpty {
            parts.append("stickers:\(rendering.stickers.count)")
        }
        if includesCard {
            switch rendering.card.look {
            case .oshiColor:
                break
            case .glass:
                parts.append("cardGlass")
            case .oshiPhoto:
                parts.append("cardPhoto")
            }
            if rendering.card.isListTranslucent {
                parts.append("listGlass")
            }
        }
        return parts.isEmpty ? "standard" : parts.joined(separator: ",")
    }
}

extension View {
    /// 描いている着せ替えを UI テストから読む口を置く（`AppearanceUITestMarker`）。`isEnabled` が false なら何も置かない。
    /// `includesCard` はカードの見た目も値に入れるか（カードの見た目が効くホームだけ true）。
    func appearanceUITestMarker(
        _ identifier: String,
        rendering: AppearanceRendering,
        includesCard: Bool = false,
        isEnabled: Bool = LaunchOptions.usesInMemoryStore
    ) -> some View {
        overlay(alignment: .topLeading) {
            if isEnabled {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: AppearanceUITestMarker.value(of: rendering, includesCard: includesCard)))
                    .accessibilityIdentifier(identifier)
                    .allowsHitTesting(false)
            }
        }
    }
}

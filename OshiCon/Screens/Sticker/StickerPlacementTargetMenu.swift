//
//  StickerPlacementTargetMenu.swift
//  OshiCon
//

import SwiftUI

/// ステッカーの置き方の行き先（画面 × 共通・推しごと）の名前。
nonisolated enum StickerPlacementTargetText {
    /// 画面の名前（`ホーム`・`予定の詳細`）。
    static func screenTitle(_ screen: StickerScreen, locale: Locale = .app) -> String {
        switch screen {
        case .home:
            String(localized: LocalizedStringResource("ホーム", locale: locale))
        case .eventDetail:
            String(localized: LocalizedStringResource("予定の詳細", locale: locale))
        }
    }

    /// 共通・推しの名前（共通は `すべて`。ホームの絞り込みと同じ）。推しが見つからなければ `すべて`。
    static func scopeTitle(_ scope: StickerScope, oshis: [Oshi], locale: Locale = .app) -> String {
        guard let oshiID = scope.oshiID, let oshi = oshis.first(where: { $0.id == oshiID }) else {
            return String(localized: LocalizedStringResource("すべて", locale: locale))
        }
        return oshi.name
    }

    /// 切り替えに出す名前（`ホーム · すべて`・`予定の詳細 · LUMINA`）。
    static func title(_ target: StickerPlacementTarget, oshis: [Oshi], locale: Locale = .app) -> String {
        "\(screenTitle(target.screen, locale: locale)) · \(scopeTitle(target.scope, oshis: oshis, locale: locale))"
    }
}

/// 置く画面の上の、行き先（画面と推し）の切り替え。押すとメニューで画面と推しを選ぶ。
struct StickerPlacementTargetMenu: View {
    let target: StickerPlacementTarget
    let oshis: [Oshi]
    let onSelect: (StickerPlacementTarget) -> Void

    @Environment(\.appTheme) private var theme

    var body: some View {
        Menu {
            Section("置く画面") {
                ForEach(StickerScreen.allCases, id: \.self) { screen in
                    choice(
                        title: StickerPlacementTargetText.screenTitle(screen),
                        isSelected: target.screen == screen,
                        target: StickerPlacementTarget(screen: screen, scope: target.scope)
                    )
                }
            }
            Section("推し") {
                choice(
                    title: StickerPlacementTargetText.scopeTitle(.common, oshis: oshis),
                    isSelected: target.scope == .common,
                    target: StickerPlacementTarget(screen: target.screen, scope: .common)
                )
                ForEach(oshis) { oshi in
                    choice(
                        title: oshi.name,
                        isSelected: target.scope == .oshi(oshi.id),
                        target: StickerPlacementTarget(screen: target.screen, scope: .oshi(oshi.id))
                    )
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: target.screen == .home ? "house.fill" : "calendar")
                    .imageScale(.small)
                Text(verbatim: StickerPlacementTargetText.title(target, oshis: oshis))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .imageScale(.small)
                    .fontWeight(.bold)
            }
            .font(theme.typography.text(.subheadline, weight: .bold))
            .foregroundStyle(theme.palette.onSurface.color)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(theme.palette.surface.color.opacity(0.92), in: Capsule())
            .overlay(Capsule().strokeBorder(theme.palette.outlineVariant.color, lineWidth: 0.5))
        }
        .accessibilityLabel(Text("置く画面"))
        .accessibilityValue(Text(verbatim: StickerPlacementTargetText.title(target, oshis: oshis)))
        .accessibilityIdentifier("stickerPlacement.target")
    }

    private func choice(title: String, isSelected: Bool, target: StickerPlacementTarget) -> some View {
        Button {
            onSelect(target)
        } label: {
            if isSelected {
                Label(title, systemImage: "checkmark")
            } else {
                Text(verbatim: title)
            }
        }
    }
}

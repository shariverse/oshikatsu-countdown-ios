//
//  AppearanceEditorEffects.swift
//  OshiCon
//

import SwiftUI

/// 設定のトレーのタブの下の札。タブの設定が効く画面（ホーム・予定の詳細・シェア・ホーム画面）と、どの推しの分か（推しごと・全員共通）。
///
/// - 効く画面は記号と名前の札。効かない画面は薄くして打ち消し線を引く（`AppearanceEditorTab.effects`）
/// - 右端に、推しごとのタブなら「ミナトの分」（「すべて」なら「共通の分」）、全員共通のタブなら「全員共通」
/// - 幅に収まらないとき（長い訳・大きな文字）は、横に送る
///
/// 読み上げでは 1 つの要素にし、名前を「効く画面」、値を効く画面とどの推しの分かにする（`ホーム、予定の詳細、ミナトの分`）。
struct AppearanceEditorEffects: View {
    let tab: AppearanceEditorTab
    /// 推しの帯で選んでいる推しの名前（「すべて」なら nil）。
    let editingOshiName: String?

    @Environment(\.appTheme) private var theme
    @Environment(\.locale) private var locale

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 5) {
                effectChips
                Spacer(minLength: 8)
                scopeChip
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    effectChips
                    scopeChip
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("効く画面")
        .accessibilityValue(Text(verbatim: accessibilityValue))
        .accessibilityIdentifier("appearance.effects")
    }

    private var effectChips: some View {
        ForEach(tab.effects, id: \.self) { effect in
            HStack(spacing: 3) {
                Image(systemName: effect.screen.systemImage)
                    .imageScale(.small)
                Text(verbatim: effect.screen.title(locale: locale))
                    .strikethrough(!effect.isApplied)
                    .lineLimit(1)
            }
            .font(theme.typography.text(.caption2))
            .foregroundStyle((effect.isApplied ? theme.palette.onSurface : theme.palette.onSurfaceVariant).color)
            .opacity(effect.isApplied ? 1 : 0.7)
            .padding(.horizontal, 8)
            .frame(minHeight: 22)
            .background(theme.palette.surfaceContainer.color, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(theme.palette.outlineVariant.color)
            }
        }
    }

    private var scopeChip: some View {
        let isPerOshi = tab.scope == .perOshi
        return HStack(spacing: 3) {
            Image(systemName: isPerOshi && editingOshiName != nil ? "person" : "person.2")
                .imageScale(.small)
            Text(verbatim: scopeTitle)
                .lineLimit(1)
        }
        .font(theme.typography.text(.caption2, weight: .bold))
        .foregroundStyle((isPerOshi ? theme.palette.onBrandContainer : theme.palette.onSurface).color)
        .padding(.horizontal, 8)
        .frame(minHeight: 22)
        .background((isPerOshi ? theme.palette.brandContainer : theme.palette.surfaceContainerHigh).color, in: Capsule())
    }

    /// どの推しの分か（`ミナトの分`・`共通の分`・`全員共通`）。
    private var scopeTitle: String {
        switch tab.scope {
        case .perOshi:
            if let editingOshiName {
                String(localized: LocalizedStringResource("\(editingOshiName)の分", locale: locale))
            } else {
                String(localized: LocalizedStringResource("共通の分", locale: locale))
            }
        case .shared:
            String(localized: LocalizedStringResource("全員共通", locale: locale))
        }
    }

    private var accessibilityValue: String {
        let applied = tab.effects.filter(\.isApplied).map { $0.screen.title(locale: locale) }
        return EventText.joinedForSpeech(applied + [scopeTitle], locale: locale)
    }
}

/// 全員共通のタブで推しの帯の推しを選んでいるときに、タブの中身のいちばん上に添える注記
/// （`ミナトを選んでいても、飾りはすべての推しの画面に効きます`）。
struct AppearanceSharedScopeNote: View {
    let tab: AppearanceEditorTab
    let editingOshiName: String

    @Environment(\.appTheme) private var theme

    var body: some View {
        Group {
            switch tab {
            case .decoration:
                Text("\(editingOshiName)を選んでいても、飾りはすべての推しの画面に効きます")
            case .card:
                Text("\(editingOshiName)を選んでいても、カードの見た目はすべての推しの画面に効きます")
            case .icon:
                Text("\(editingOshiName)を選んでいても、アイコンは全員共通です")
            case .background, .sticker:
                EmptyView()
            }
        }
        .font(theme.typography.text(.footnote))
        .foregroundStyle(theme.palette.onSurfaceVariant.color)
        .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview("効く画面") {
    VStack(alignment: .leading, spacing: 12) {
        ForEach(AppearanceEditorTab.allCases) { tab in
            AppearanceEditorEffects(tab: tab, editingOshiName: "ミナト")
        }
        AppearanceEditorEffects(tab: .background, editingOshiName: nil)
        AppearanceSharedScopeNote(tab: .decoration, editingOshiName: "ミナト")
    }
    .padding()
}

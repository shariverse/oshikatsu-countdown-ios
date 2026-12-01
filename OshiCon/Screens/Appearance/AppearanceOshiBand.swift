//
//  AppearanceOshiBand.swift
//  OshiCon
//

import SwiftUI

/// 着せ替えの画面の推しの帯。どの推しの着せ替えを変えるかを、画面の 1 か所で選ぶ（「すべて」＝共通と、推しの並びの推し）。
///
/// - 縦向きの iPhone では見本の上、iPad・横向きでは設定の列のいちばん上に置く（`AppearanceSettingsScreen`・`AppearanceEditorTray`）
/// - 選んだ推しは見本にも映す（ホームの見本をその推しで絞り込み、予定の詳細とシェアのカードの見本にその推しの予定を出す）
/// - 推しごとのタブ（背景・ステッカー）は選んだ推しの分を変え、全員共通のタブ（飾り・カード・アイコン）は選んでいても全員に効く（タブの下の札）
/// - その推しだけの着せ替えがある推し（「すべて」は共通の着せ替え）には、右上に点を付ける（`AppearanceSettings.hasOwnAppearance(for:)`）
///
/// 読み上げはホームの「推しで絞り込む」と同じ形にする（帯の名前と、名前で読むボタン。選んでいるかと、点があれば「推しの着せ替えあり」を添える）。
struct AppearanceOshiBand: View {
    /// 登録した推し（推しの並び）。
    let oshis: [Oshi]
    /// 選んでいる推し（「すべて」なら nil）。
    @Binding var selection: Oshi.ID?
    let settings: AppearanceSettings

    @Environment(\.appTheme) private var theme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                AppearanceOshiBandChip(
                    oshi: nil,
                    isSelected: selection == nil,
                    hasOwnAppearance: settings.hasOwnAppearance(for: nil),
                    identifier: "appearance.oshi.common"
                ) {
                    selection = nil
                }
                ForEach(Array(oshis.enumerated()), id: \.element.id) { index, oshi in
                    AppearanceOshiBandChip(
                        oshi: oshi,
                        isSelected: selection == oshi.id,
                        hasOwnAppearance: settings.hasOwnAppearance(for: oshi.id),
                        identifier: "appearance.oshi.\(index)"
                    ) {
                        selection = oshi.id
                    }
                }
            }
            // 右上の点の縁が切れないよう、上下に少し空ける
            .padding(.vertical, 3)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("着せ替える推し")
    }
}

/// 推しの帯の 1 つ（「すべて」か推し）。丸い写真（「すべて」は人の記号）と名前を並べ、押すとその推しを選ぶ。
private struct AppearanceOshiBandChip: View {
    /// 推し。「すべて」なら nil。
    let oshi: Oshi?
    let isSelected: Bool
    /// その推しだけの着せ替えがあるか（右上の点）。
    let hasOwnAppearance: Bool
    let identifier: String
    let action: () -> Void

    @Environment(\.appTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    /// 丸い写真の直径（pt）。
    private static let avatarSize: CGFloat = 30
    /// 右上の点の直径（pt）。
    private static let markSize: CGFloat = 9

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                avatar
                Group {
                    if let oshi {
                        Text(verbatim: oshi.name)
                    } else {
                        Text("すべて")
                    }
                }
                .font(theme.typography.text(.footnote, weight: isSelected ? .bold : .regular))
                .lineLimit(1)
            }
            .foregroundStyle((isSelected ? theme.palette.onBrand : theme.palette.onSurface).color)
            .padding(.leading, 4)
            .padding(.trailing, 12)
            .frame(minHeight: 38)
            .background((isSelected ? theme.palette.brand : theme.palette.surface).color, in: Capsule())
            .overlay {
                if !isSelected {
                    Capsule()
                        .strokeBorder(theme.palette.outlineVariant.color)
                }
            }
            .overlay(alignment: .topTrailing) {
                if hasOwnAppearance {
                    Circle()
                        .fill((isSelected ? theme.palette.onBrand : theme.palette.brand).color)
                        .frame(width: Self.markSize, height: Self.markSize)
                        .overlay {
                            Circle()
                                .strokeBorder(theme.palette.background.color, lineWidth: 2)
                        }
                        .offset(x: 1, y: -1)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(oshi.map { Text(verbatim: $0.name) } ?? Text("すべて"))
        .accessibilityValue(markText)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder private var avatar: some View {
        if let oshi {
            OshiPhotoAvatar(oshi: oshi, size: Self.avatarSize)
        } else {
            Image(systemName: "person.2")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.palette.onSurface.color)
                .frame(width: Self.avatarSize, height: Self.avatarSize)
                .background(theme.palette.surfaceContainerHigh.color, in: Circle())
        }
    }

    /// 右上の点の読み上げ。推しは「推しの着せ替えあり」、「すべて」は「共通の着せ替えあり」。点が無ければ読まない。
    private var markText: Text {
        guard hasOwnAppearance else {
            return Text(verbatim: "")
        }
        return oshi == nil ? Text("共通の着せ替えあり") : Text("推しの着せ替えあり")
    }
}

#Preview("推しの帯") {
    @Previewable @State var selection: Oshi.ID?
    let oshis = [Oshi(name: "LUMINA", color: .pink), Oshi(name: "ミナト", color: .navy), Oshi(name: "レオ", color: .mint)]
    AppearanceOshiBand(oshis: oshis, selection: $selection, settings: AppearanceSettings(backgroundPhotoFileName: "common.jpg"))
        .padding()
}

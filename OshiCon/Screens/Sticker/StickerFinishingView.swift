//
//  StickerFinishingView.swift
//  OshiCon
//

import SwiftUI

/// 仕上げ（C5）。明るい地と暗い地で見え方を出し、白いふちと影を選んで保存する。
///
/// 白いふちと影の既定はどちらも ON。ふちの太さは選ばせない。選んだものは、置くときの既定になる（置いた後も 1 枚ずつ変えられる）。
struct StickerFinishingView: View {
    let model: StickerMakerModel
    /// 保存する。`place` が true なら、保存して置く画面を開く。
    let onSave: (_ place: Bool) -> Void

    @Environment(\.appTheme) private var theme
    @Environment(AppearanceStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    preview(colorScheme: .light, title: "明るい地")
                    preview(colorScheme: .dark, title: "暗い地")
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("仕上がりの見本"))
                .accessibilityIdentifier("stickerMaker.finishPreview")
                options
                Text("置いた後も、1 枚ずつ変えられます")
                    .font(theme.typography.text(.caption))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: 10) {
                    Button {
                        onSave(true)
                    } label: {
                        Label("保存して置く", systemImage: "house.fill")
                    }
                    .buttonStyle(StickerWideButtonStyle(isProminent: true))
                    .accessibilityIdentifier("stickerMaker.saveAndPlace")
                    Button("保存して一覧に足すだけ") {
                        onSave(false)
                    }
                    .buttonStyle(StickerWideButtonStyle(isProminent: false))
                    .accessibilityIdentifier("stickerMaker.save")
                }
                .disabled(model.isWorking || store.settings.isStickerShelfFull)
                if store.settings.isStickerShelfFull {
                    Text("作っておけるステッカーは \(StickerPlacementRules.maxShelfCount) 枚までです。棚から削除してから作ってください")
                        .font(theme.typography.text(.caption))
                        .foregroundStyle(theme.palette.destructive.color)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)
        }
    }

    /// 地（テーマの模様）の上に、ステッカーを少し傾けて置いた見本。
    private func preview(colorScheme: ColorScheme, title: LocalizedStringKey) -> some View {
        VStack(spacing: 6) {
            ZStack {
                ThemeScreenBackground()
                if let image = model.hasOutline ? model.outlinedImage : model.export?.image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .shadow(
                            color: .black.opacity(model.hasShadow ? StickerShadowStyle.opacity(isDark: colorScheme == .dark) : 0),
                            radius: 4,
                            y: 3
                        )
                        .rotationEffect(.degrees(-6))
                        .padding(22)
                }
            }
            .environment(\.colorScheme, colorScheme)
            .frame(height: 260)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(theme.palette.outlineVariant.color, lineWidth: 0.5))
            Text(title)
                .font(theme.typography.text(.caption))
                .foregroundStyle(theme.palette.onSurfaceVariant.color)
        }
        .frame(maxWidth: .infinity)
    }

    private var options: some View {
        VStack(spacing: 0) {
            toggle(
                title: "白いふち",
                detail: "まわりを白で縁取ります",
                isOn: Binding { model.hasOutline } set: { model.hasOutline = $0 },
                identifier: "stickerMaker.outline"
            )
            Divider()
                .padding(.leading, 16)
            toggle(
                title: "影",
                detail: "下に薄い影を落とします",
                isOn: Binding { model.hasShadow } set: { model.hasShadow = $0 },
                identifier: "stickerMaker.shadow"
            )
        }
        .background(theme.palette.surface.color, in: RoundedRectangle(cornerRadius: theme.shape.section))
        .themeCardBorder(RoundedRectangle(cornerRadius: theme.shape.section))
    }

    private func toggle(title: LocalizedStringKey, detail: LocalizedStringKey, isOn: Binding<Bool>, identifier: String) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(theme.typography.text(.body, weight: .bold))
                Text(detail)
                    .font(theme.typography.text(.caption))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityIdentifier(identifier)
    }
}

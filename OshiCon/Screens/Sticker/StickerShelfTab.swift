//
//  StickerShelfTab.swift
//  OshiCon
//

import SwiftUI

/// 着せ替えの画面の「ステッカー」のタブの中身（1.5.0 のデザインのキャンバスの B2）。
///
/// - 置いたステッカーの枚数（ホーム・予定の詳細）と「置き方を変える」
/// - 作ったステッカーの棚。押すと、そのステッカーを足して置く画面を開く。長押しのメニューで棚から削除する（置いたものも消える）
/// - 「作る」（`onMake` を渡したときだけ）
///
/// 着せ替えの画面の設定のトレー（`AppearanceEditorTray`）が、推しの帯で選んでいる推しを渡して置く。置く画面と作る画面は着せ替えの画面（`AppearanceSettingsScreen`）が開く。
struct StickerShelfTab: View {
    /// 推しの帯で選んでいる推し（共通なら nil）。
    let oshiID: Oshi.ID?
    /// 置く画面を開く。棚のステッカーを押したときはそのステッカーを渡す（nil なら置き方を変えるだけ）。
    let onPlace: (ShelfSticker?) -> Void
    /// 「作る」を押したとき。nil なら「作る」を出さない。
    var onMake: (() -> Void)?

    @Environment(AppearanceStore.self) private var store
    @Environment(\.appTheme) private var theme
    /// 棚から削除しようとしているステッカー（確かめる前）。
    @State private var deleting: ShelfSticker?

    /// 棚のステッカーの枠の大きさ（pt）。
    private static let itemSize: CGFloat = 64

    private var scope: StickerScope {
        StickerScope(oshiID: oshiID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            placedRow
            VStack(alignment: .leading, spacing: 8) {
                Text("作ったステッカー")
                    .font(theme.typography.text(.footnote, weight: .bold))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                    + Text(verbatim: "  \(store.stickerShelf.count) / \(StickerPlacementRules.maxShelfCount)")
                    .font(theme.typography.numeral(size: 13, weight: .bold, relativeTo: .footnote))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                shelf
            }
            Text("押すと、そのステッカーを足して置く画面を開きます。ステッカーは地に置き、カードの後ろに入ります")
                .font(theme.typography.text(.caption))
                .foregroundStyle(theme.palette.onSurfaceVariant.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .confirmationDialog(
            "このステッカーを削除しますか？",
            isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } },
            titleVisibility: .visible,
            presenting: deleting
        ) { sticker in
            Button("削除", role: .destructive) {
                store.deleteSticker(fileName: sticker.fileName)
            }
            .accessibilityIdentifier("stickerShelf.confirmDelete")
            Button("キャンセル", role: .cancel) {}
        } message: { _ in
            Text("置いたステッカーも、すべての画面から消えます。")
        }
    }

    private var placedRow: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("置いたステッカー")
                    .font(theme.typography.text(.subheadline, weight: .bold))
                Text(verbatim: placedSummary)
                    .font(theme.typography.text(.caption))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                    .accessibilityIdentifier("stickerShelf.placedCount")
            }
            Spacer(minLength: 0)
            Button("置き方を変える") {
                onPlace(nil)
            }
            .buttonStyle(StickerBarButtonStyle(isProminent: true))
            .accessibilityIdentifier("stickerShelf.place")
        }
    }

    /// 置いた枚数（`ホーム 4 / 10 · 予定の詳細 3 / 10`）。推しを選んでいるときは、その推しの分の枚数。
    private var placedSummary: String {
        let limit = StickerPlacementRules.maxStickersPerTarget
        return StickerScreen.allCases.map { screen in
            let count = store.stickerPlacements(for: StickerPlacementTarget(screen: screen, scope: scope)).count
            return "\(StickerPlacementTargetText.screenTitle(screen)) \(count) / \(limit)"
        }
        .joined(separator: " · ")
    }

    private var shelf: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if let onMake {
                    Button(action: onMake) {
                        VStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 20, weight: .bold))
                            Text("作る")
                                .font(theme.typography.text(.caption, weight: .bold))
                        }
                        .foregroundStyle(theme.palette.brand.color)
                        .frame(width: Self.itemSize, height: Self.itemSize)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                                .foregroundStyle(theme.palette.brand.color)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(store.settings.isStickerShelfFull)
                    .accessibilityLabel(Text("ステッカーを作る"))
                    .accessibilityIdentifier("stickerShelf.make")
                }
                if store.stickerShelf.isEmpty {
                    Text("まだステッカーがありません")
                        .font(theme.typography.text(.footnote))
                        .foregroundStyle(theme.palette.onSurfaceVariant.color)
                        .frame(height: Self.itemSize)
                }
                ForEach(Array(store.stickerShelf.enumerated()), id: \.element.id) { index, sticker in
                    Button {
                        onPlace(sticker)
                    } label: {
                        StickerImageView(
                            fileName: sticker.fileName,
                            hasOutline: sticker.hasOutline,
                            hasShadow: false,
                            side: Self.itemSize - 14
                        )
                            .frame(width: Self.itemSize, height: Self.itemSize)
                            .background(theme.palette.surfaceContainer.color, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("棚から削除", systemImage: "trash", role: .destructive) {
                            deleting = sticker
                        }
                    }
                    .accessibilityLabel(Text("ステッカー \(index + 1)"))
                    .accessibilityHint(Text("押すと、足して置く画面を開きます"))
                    .accessibilityActions {
                        Button("棚から削除") {
                            deleting = sticker
                        }
                    }
                    .accessibilityIdentifier("stickerShelf.item")
                }
            }
            .padding(.vertical, 2)
        }
    }
}

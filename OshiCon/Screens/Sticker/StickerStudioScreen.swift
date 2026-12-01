//
//  StickerStudioScreen.swift
//  OshiCon
//

import SwiftData
import SwiftUI

/// ステッカーの棚と置く画面を、着せ替えの画面を通さずに開く画面（UI テストとスクリーンショットの口。`-openStickerStudio`）。
///
/// 着せ替えの画面の「ステッカー」のタブ（`StickerShelfTab`）は、着せ替えの画面の作り直しが develop に入った後でつなぐ。
/// それまでの間、タブの中身と置く画面をここから確かめる。メモリ上のストアのときだけ開く。
struct StickerStudioScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppearanceStore.self) private var store
    @Environment(\.appTheme) private var theme
    @Query(sort: OshiConStore.oshiOrder) private var storedOshis: [StoredOshi]
    /// 推しの帯で選んでいる推し（共通なら nil）。
    @State private var oshiID: Oshi.ID?
    /// 置く画面の行き先の画面。
    @State private var screen = StickerScreen.home
    /// 開いている置く画面。
    @State private var placing: Placing?
    /// 「作る」で、作る画面を開く。
    @State private var isMaking = false

    /// 開く置く画面。
    struct Placing: Identifiable {
        let id = UUID()
        let target: StickerPlacementTarget
        let adding: ShelfSticker?
    }

    private var oshis: [Oshi] {
        storedOshis.map(OshiConStore.oshi(from:))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Picker("置く画面", selection: $screen) {
                            ForEach(StickerScreen.allCases, id: \.self) { screen in
                                Text(verbatim: StickerPlacementTargetText.screenTitle(screen)).tag(screen)
                            }
                        }
                        .accessibilityIdentifier("stickerStudio.screen")
                        Picker("推し", selection: $oshiID) {
                            Text(verbatim: StickerPlacementTargetText.scopeTitle(.common, oshis: oshis)).tag(Oshi.ID?.none)
                            ForEach(oshis) { oshi in
                                Text(verbatim: oshi.name).tag(Oshi.ID?.some(oshi.id))
                            }
                        }
                        .accessibilityIdentifier("stickerStudio.oshi")
                    }
                    StickerShelfTab(oshiID: oshiID) { sticker in
                        place(sticker)
                    } onMake: {
                        isMaking = true
                    }
                }
                .padding()
            }
            .background(ThemeScreenBackground())
            .navigationTitle("ステッカー")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
            }
        }
        // 「保存して置く」で、作ったステッカーを足して置く画面を開く
        .stickerMaker(isPresented: $isMaking) { sticker, place in
            if place {
                Task {
                    // 作る画面が閉じきってから開く
                    try? await Task.sleep(for: .milliseconds(450))
                    self.place(sticker)
                }
            }
        }
        .fullScreenCover(item: $placing) { placing in
            StickerPlacementScreen(settings: store.settings, target: placing.target, oshis: oshis, addingSticker: placing.adding)
        }
    }
}

extension StickerStudioScreen {
    /// 今の行き先の置く画面を開く。`sticker` を渡したら、開いたらすぐ足す。
    private func place(_ sticker: ShelfSticker?) {
        placing = Placing(target: StickerPlacementTarget(screen: screen, scope: StickerScope(oshiID: oshiID)), adding: sticker)
    }
}

/// 起動引数 `-openStickerStudio`（メモリ上のストアのとき）で、起動したらステッカーの棚の画面（`StickerStudioScreen`）を開く。
struct StickerStudioLauncher: ViewModifier {
    @State private var isPresented = LaunchOptions.opensStickerStudio

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                StickerStudioScreen()
            }
    }
}

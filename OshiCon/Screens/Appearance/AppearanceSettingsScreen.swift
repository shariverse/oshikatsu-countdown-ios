//
//  AppearanceSettingsScreen.swift
//  OshiCon
//

import SwiftData
import SwiftUI

/// 着せ替え（Plus）の画面。設定画面の「着せ替え」の行から開く。
///
/// - 推しの帯（`AppearanceOshiBand`）: どの推しの着せ替えを変えるかを、画面の 1 か所で選ぶ（「すべて」＝共通と推しごと）。
///   縦向きの iPhone では見本の上、iPad・横向きでは設定の列のいちばん上に置く。選んだ推しは見本にも映す。推しがいなければ出さない
/// - 見本の舞台（`AppearancePreviewStage`）: ホーム・予定の詳細・シェアのカードの見本を大きく置き、選んだ写真・ON/OFF・暗幕とぼかし・飾りをその場で映す
///   （Plus でなくても試着できる）。見本の下の切り替えと見本の外側の横のスワイプで見本を替え、「全画面」で全画面の試着（`AppearanceTryOnScreen`）を開く。
///   見本を押すと、押した所（地・先頭のカード）を変えるタブを開く（`open(_:)`）
/// - 設定のトレー（`AppearanceEditorTray`）: タブ（`AppearanceEditorTab`。背景・ステッカー・飾り・カード・アイコン）に分けた設定。
///   「アイコン」のタブの間は、見本の舞台の代わりにアプリアイコンの見本（`AppearanceIconPreview`）を置く
/// - ステッカー: 「ステッカー」のタブの棚・「置き方を変える」と、見本の中のステッカーを押したときに、置く画面（`StickerPlacementScreen`）を全画面で開く。
///   行き先は、映している見本の画面（予定の詳細ならその画面、ほかはホーム）× 推しの帯で選んだ推し（「すべて」なら共通）。「作る」で作る画面を開く
/// - 見本はスクロールする設定の外に置き、どの設定を変えているときも見えるようにする。幅の狭い画面では見本を上、トレーを下に置き、
///   幅の広い画面では見本を左、トレーを右に並べる（`AppearancePreviewLayout`）。
///   見本の下のトレーは、つまみを引き上げると広がり、そのぶん見本を小さくする（`isTrayExpanded`）
/// - Plus でない人も写真と設定を保存でき（`AppearanceStore`）、バーの「Plus で使う」から課金画面（`\.openPlusPaywall`）を開ける。
///   見本には「試着中」の札を添える。Plus の人には使えていることを示す
///
/// 見本とトレーに場所を空けるため、開いている間はタブバーを隠す。
struct AppearanceSettingsScreen: View {
    @Environment(\.isPlusUnlocked) private var isPlusUnlocked
    @Environment(\.openPlusPaywall) private var openPlusPaywall
    @Environment(\.appTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppearanceStore.self) private var store
    @Query(sort: OshiConStore.oshiOrder)
    private var storedOshis: [StoredOshi]

    /// 映している見本。全画面の試着と同じものを切り替える。
    @State private var previewKind = AppearancePreview.Kind.home
    /// 推しの帯で選んでいる推し（「すべて」なら nil）。推しごとのタブ（背景）はこの推しの分を変え、
    /// 見本のホームをその推しで絞り込み、予定の詳細とシェアのカードにその推しの予定を出す。
    @State private var editingOshiID: Oshi.ID?
    /// 設定のトレーで選んでいるタブ。
    @State private var editorTab = AppearanceEditorTab.background
    /// 見本の下のトレーを引き上げて、設定を広げているか（左右に並べるときは使わない）。
    @State private var isTrayExpanded = false
    /// 背景の写真を読んでいる・取り込んでいる間は true。推しの帯を替えさせない（取り込む先の推しを変えない）。
    @State private var isImportingPhoto = false
    /// 見本の上に置く推しの帯の高さ（pt。余白を含む）。見本の大きさを決めるときに空ける。
    @State private var topBandHeight: CGFloat = 52
    /// 全画面の試着を出しているか。
    @State private var isTryingOn = false
    /// 全画面の試着の「Plus で使う」を押した。全画面が閉じきってから課金画面を開く（重ねて出せないため）。
    @State private var opensPaywallAfterTryOn = false
    /// 開いているステッカーの置く画面。
    @State private var placingSticker: StickerPlacingRequest?
    /// 「ステッカー」のタブの「作る」で、作る画面を開く。
    @State private var isMakingSticker = false

    /// ステッカーの置く画面を開く頼み。
    struct StickerPlacingRequest: Identifiable {
        let id = UUID()
        let target: StickerPlacementTarget
        /// 開いたらすぐ足すステッカー（棚のステッカーを押したとき）。
        let adding: ShelfSticker?
    }

    /// 作る画面が閉じきるまで待つ時間。閉じている途中に置く画面（全画面）を出すと出せない。
    private static let coverPresentationDelay = Duration.milliseconds(450)

    var body: some View {
        let oshis = storedOshis.map(OshiConStore.oshi(from:))
        // 選んでいた推しが消えたら「すべて」に戻す
        let editingOshiID = HomeContent.validSelection(editingOshiID, among: oshis.map(\.id))
        GeometryReader { proxy in
            let isAccessibilitySize = dynamicTypeSize.isAccessibilitySize
            let arrangement = AppearancePreviewLayout(containerSize: proxy.size, isAccessibilitySize: isAccessibilitySize).arrangement
            // 縦向きの iPhone では、推しの帯を見本の上に置く（iPad・横向きでは設定の列のいちばん上）
            let showsBandOnTop = arrangement == .pinnedTop && !oshis.isEmpty
            let layout = AppearancePreviewLayout(
                containerSize: proxy.size,
                isAccessibilitySize: isAccessibilitySize,
                reservedTopHeight: showsBandOnTop ? topBandHeight : 0,
                isTrayExpanded: isTrayExpanded
            )
            // 回転などで並べ方が変わっても、見本とトレーを作り直さない（スクロールの位置と読んだ写真を保つ）よう、並べ方だけを替える
            let stack = layout.arrangement == .sideBySide
                ? AnyLayout(HStackLayout(spacing: 0))
                : AnyLayout(VStackLayout(spacing: 0))
            stack {
                VStack(spacing: 0) {
                    if showsBandOnTop {
                        oshiBand(oshis: oshis, selection: editingOshiID)
                    }
                    if editorTab == .icon {
                        // アプリアイコンはホーム・予定の詳細・シェアの見本に映らないので、アイコンの見本にする
                        AppearanceIconPreview(layout: layout)
                            .overlay(alignment: .top) {
                                if !isPlusUnlocked {
                                    AppearanceTryOnTag()
                                        .padding(.top, AppearancePreviewLayout.verticalPadding)
                                }
                            }
                    } else {
                        AppearancePreviewStage(
                            layout: layout,
                            oshis: oshis,
                            editingOshiID: editingOshiID,
                            tab: editorTab,
                            kind: $previewKind,
                            onFullScreen: {
                                isTryingOn = true
                            },
                            onSelectRegion: open
                        )
                    }
                }
                AppearanceEditorTray(
                    oshis: oshis,
                    arrangement: layout.arrangement,
                    showsOshiBand: layout.arrangement == .sideBySide && !oshis.isEmpty,
                    editingOshiID: editingOshiBinding(validated: editingOshiID),
                    tab: $editorTab,
                    isImportingPhoto: $isImportingPhoto,
                    isExpanded: $isTrayExpanded,
                    onPlaceSticker: { sticker in
                        placeSticker(sticker, oshiID: editingOshiID)
                    },
                    onMakeSticker: {
                        isMakingSticker = true
                    }
                )
                // 「保存して置く」で、作ったステッカーを足して置く画面を開く（作る画面が閉じきってから）
                .stickerMaker(isPresented: $isMakingSticker) { sticker, place in
                    guard place else {
                        return
                    }
                    Task {
                        try? await Task.sleep(for: Self.coverPresentationDelay)
                        placeSticker(sticker, oshiID: editingOshiID)
                    }
                }
            }
            .fullScreenCover(item: $placingSticker) { request in
                StickerPlacementScreen(settings: store.settings, target: request.target, oshis: oshis, addingSticker: request.adding)
            }
        }
        .background {
            ThemeScreenBackground()
                .ignoresSafeArea()
        }
        .navigationTitle("着せ替え")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                plusItem
            }
            .hidingSharedBarBackground()
        }
        .fullScreenCover(isPresented: $isTryingOn) {
            // 全画面が閉じきってから課金画面を開く
            if opensPaywallAfterTryOn {
                opensPaywallAfterTryOn = false
                openPlusPaywall()
            }
        } content: {
            AppearanceTryOnScreen(oshis: oshis, editingOshiID: editingOshiID, kind: $previewKind) {
                opensPaywallAfterTryOn = true
                isTryingOn = false
            }
        }
        // 見本とトレーに場所を空けるため、開いている間はタブバーを隠す
        .hidesTabBar()
    }

    // MARK: - 推しの帯

    /// 見本の上に置く推しの帯。高さを測り、見本の大きさを決めるときに空ける。
    private func oshiBand(oshis: [Oshi], selection: Oshi.ID?) -> some View {
        AppearanceOshiBand(oshis: oshis, selection: editingOshiBinding(validated: selection), settings: store.settings)
            .disabled(isImportingPhoto)
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .padding(.top, 6)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                topBandHeight = height
            }
    }

    /// 推しの帯の選択。読むときは、消えた推しを「すべて」に戻した値（`validated`）を返す。
    private func editingOshiBinding(validated: Oshi.ID?) -> Binding<Oshi.ID?> {
        Binding {
            validated
        } set: { oshiID in
            editingOshiID = oshiID
        }
    }

    // MARK: - 見本を押したとき

    /// 見本の所を押したとき、その所を変えるタブを開く（地 → 背景、先頭のカード → カード、置いたステッカー → ステッカー）。
    /// ステッカーは、あわせて置く画面を開く。
    private func open(_ region: AppearancePreviewRegion) {
        withAnimation(reduceMotion ? nil : .snappy) {
            editorTab = region.editorTab
        }
        if region == .stickers {
            let oshis = storedOshis.map(OshiConStore.oshi(from:))
            placeSticker(nil, oshiID: HomeContent.validSelection(editingOshiID, among: oshis.map(\.id)))
        }
    }

    /// ステッカーの置く画面を開く。行き先は、映している見本の画面（予定の詳細ならその画面、ほかはホーム）× 推し `oshiID`（nil なら共通）。
    /// `sticker` を渡したら、開いたらすぐ足す。
    private func placeSticker(_ sticker: ShelfSticker?, oshiID: Oshi.ID?) {
        let screen: StickerScreen = previewKind == .eventDetail ? .eventDetail : .home
        let target = StickerPlacementTarget(screen: screen, scope: StickerScope(oshiID: oshiID))
        placingSticker = StickerPlacingRequest(target: target, adding: sticker)
    }

    // MARK: - Plus の案内

    /// バーの右の Plus の案内。Plus でない人には課金画面を開く「Plus で使う」、Plus の人には使えていることの印。
    @ViewBuilder private var plusItem: some View {
        if isPlusUnlocked {
            Label {
                // 商品名なので訳さない
                Text(verbatim: "Plus")
            } icon: {
                Image(systemName: "checkmark.seal.fill")
            }
            .labelStyle(.titleAndIcon)
            .font(theme.typography.text(.footnote, weight: .bold))
            .foregroundStyle(theme.palette.brand.color)
            // バーの項目に与えられる幅が狭いと「Pl / us」と折れるので、1 行で自分の幅を取る
            .lineLimit(1)
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Plus をお使いいただけます")
            .accessibilityIdentifier("appearance.plusActive")
        } else {
            Button {
                openPlusPaywall()
            } label: {
                Text("Plus で使う")
                    .font(theme.typography.text(.footnote, weight: .bold))
                    .lineLimit(1)
                    .foregroundStyle(theme.palette.onBrand.color)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(theme.palette.brand.color, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("appearance.openPaywall")
        }
    }
}

private extension ToolbarContent {
    /// iOS 26 のバーが項目の後ろに敷くガラスの地を外す（自分で地を描くボタンと、押せない印のため）。それより前の版には地が無い。
    @ToolbarContentBuilder
    func hidingSharedBarBackground() -> some ToolbarContent {
        if #available(iOS 26.0, *) {
            sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

/// Preview で使う、空から始める着せ替えの設定（端末の設定と写真の置き場所に触れない）。
private enum AppearanceSettingsPreview {
    static func store() -> AppearanceStore {
        AppearanceStore.volatile(
            suiteName: "jp.shilokuma.OshiCon.PreviewAppearance",
            directory: FileManager.default.temporaryDirectory.appending(path: "PreviewAppearancePhotos", directoryHint: .isDirectory)
        )
    }
}

#Preview("Plus でない") {
    NavigationStack {
        AppearanceSettingsScreen()
    }
    .environment(AppearanceSettingsPreview.store())
    .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
}

#Preview("Plus（ダーク）") {
    NavigationStack {
        AppearanceSettingsScreen()
    }
    .environment(\.isPlusUnlocked, true)
    .environment(AppearanceSettingsPreview.store())
    .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
    .preferredColorScheme(.dark)
}

#Preview("大きな文字") {
    NavigationStack {
        AppearanceSettingsScreen()
    }
    .environment(AppearanceSettingsPreview.store())
    .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
    .dynamicTypeSize(.accessibility3)
}

#Preview("横向き", traits: .landscapeLeft) {
    NavigationStack {
        AppearanceSettingsScreen()
    }
    .environment(AppearanceSettingsPreview.store())
    .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
}

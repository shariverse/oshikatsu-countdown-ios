//
//  AppearanceEditorTray.swift
//  OshiCon
//

import SwiftUI

/// 着せ替えの画面の設定のトレー。見本の下（上の角を丸める）か、見本の右（角の丸い板。`AppearancePreviewLayout`）に置く。
///
/// 見本の下に置くときは、上の端のつまみ（`AppearanceTrayHandle`）を引き上げるか押すと広がり、下げるか押すと戻る（タブの上でも引ける）。
///
/// 上から、推しの帯（見本の右に置くときだけ。縦向きの iPhone では見本の上に置く）、タブ（`AppearanceEditorTab`）、
/// タブの下の札（効く画面と、推しごとか全員共通か。`AppearanceEditorEffects`）を並べ、その下に選んだタブの設定をスクロールで出す。
/// いちばん下に Plus の案内を添える。見本はトレーの外にあるので、どの設定を変えているときも見える。
/// 選んでいるタブと推しの帯の推しは画面が持つ（タブと推しによって見本を替えるため）。
///
/// タブの中身は `content(of:)` に足す。推しごとのタブ（背景・ステッカー）には、推しの帯で選んでいる推し（`editingOshiID`）を渡す。
struct AppearanceEditorTray: View {
    /// 登録した推し（推しの並び）。
    let oshis: [Oshi]
    let arrangement: AppearancePreviewLayout.Arrangement
    /// 推しの帯をトレーのいちばん上に置くか（見本の右に置くときで、推しがいるとき）。
    let showsOshiBand: Bool
    /// 推しの帯で選んでいる推し（「すべて」なら nil）。推しごとのタブは、この推しの分を変える。
    @Binding var editingOshiID: Oshi.ID?
    /// 選んでいるタブ。
    @Binding var tab: AppearanceEditorTab
    /// 背景の写真を読んでいる・取り込んでいる間は true（推しの帯を替えさせない）。
    @Binding var isImportingPhoto: Bool
    /// トレーを引き上げて広げているか（見本の下に置くときだけ使う）。
    @Binding var isExpanded: Bool
    /// 「ステッカー」のタブで、置く画面を開く（棚のステッカーを押したときはそのステッカー、「置き方を変える」は nil）。
    var onPlaceSticker: (ShelfSticker?) -> Void = { _ in }
    /// 「ステッカー」のタブの「作る」を押したとき。
    var onMakeSticker: () -> Void = {}

    @Environment(AppearanceStore.self) private var store
    @Environment(\.appTheme) private var theme
    @Environment(\.isPlusUnlocked) private var isPlusUnlocked
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 見本の下に置くときの、上の角の丸み（pt）。
    private static let cornerRadius: CGFloat = 24
    /// 見本の右に置くときの、板の角の丸み（pt）。
    private static let panelCornerRadius: CGFloat = 26
    /// 広い画面でも読みやすい、設定の幅の上限（pt）。
    private static let maximumContentWidth: CGFloat = 640

    /// 推しの帯で選んでいる推しの名前（「すべて」なら nil）。
    private var editingOshiName: String? {
        editingOshiID.flatMap { id in oshis.first { $0.id == id }?.name }
    }

    var body: some View {
        VStack(spacing: 0) {
            if arrangement == .pinnedTop {
                AppearanceTrayHandle(isExpanded: isExpanded, onChange: setExpanded)
            }
            header
                .padding(.horizontal, 16)
                .padding(.top, headerTopPadding)
                .padding(.bottom, 6)
                .frame(maxWidth: Self.maximumContentWidth)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if tab.scope == .shared, let editingOshiName {
                        AppearanceSharedScopeNote(tab: tab, editingOshiName: editingOshiName)
                    }
                    content(of: tab)
                    plusNote
                }
                .font(theme.typography.text(.subheadline))
                .foregroundStyle(theme.palette.onSurface.color)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
                .frame(maxWidth: Self.maximumContentWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            // タブを替えたら、いちばん上から出す
            .id(tab)
            // UI テストは、見本の外（トレーの設定の上）で指を動かして送る
            .accessibilityIdentifier("appearance.form")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            ground
        }
        .padding(arrangement == .sideBySide ? Self.panelMargins : EdgeInsets())
    }

    /// 選んだタブの設定。推しごとのタブには、推しの帯で選んでいる推しを渡す。
    @ViewBuilder
    private func content(of tab: AppearanceEditorTab) -> some View {
        switch tab {
        case .background:
            AppearanceBackgroundSettings(oshis: oshis, oshiID: editingOshiID, isImporting: $isImportingPhoto)
        case .sticker:
            StickerShelfTab(oshiID: editingOshiID, onPlace: onPlaceSticker, onMake: onMakeSticker)
        case .decoration:
            AppearanceDecorationSettings(oshis: oshis)
        case .card:
            AppearanceCardSettings(oshis: oshis)
        case .icon:
            AppearanceIconSettings()
        }
    }

    // MARK: - 引き上げ

    /// 見本の下に置くときは、つまみが余白を兼ねる。
    private var headerTopPadding: CGFloat {
        guard arrangement == .sideBySide else {
            return 0
        }
        return showsOshiBand ? 16 : 10
    }

    private func setExpanded(_ expanded: Bool) {
        guard expanded != isExpanded else {
            return
        }
        withAnimation(reduceMotion ? nil : .snappy) {
            isExpanded = expanded
        }
    }

    // MARK: - 上の部分（推しの帯・タブ・札）

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsOshiBand {
                VStack(alignment: .leading, spacing: 4) {
                    Text("着せ替える推し")
                        .font(theme.typography.text(.caption))
                        .foregroundStyle(theme.palette.onSurfaceVariant.color)
                        .accessibilityHidden(true)
                    AppearanceOshiBand(oshis: oshis, selection: $editingOshiID, settings: store.settings)
                        .disabled(isImportingPhoto)
                }
            }
            tabs
                // つまみだけでは細いので、タブの上でも引き上げ・引き下げできるようにする（押すとタブを替える）
                .highPriorityGesture(
                    AppearanceTrayHandle.dragGesture(onChange: setExpanded),
                    including: arrangement == .pinnedTop ? .all : .subviews
                )
            AppearanceEditorEffects(tab: tab, editingOshiName: editingOshiName)
        }
    }

    // MARK: - タブ

    private var tabs: some View {
        // とても大きな文字では、記号だけにして名前は読み上げと長押しの大きな表示で伝える
        let showsTitles = !dynamicTypeSize.isAccessibilitySize
        return HStack(spacing: 4) {
            ForEach(AppearanceEditorTab.allCases) { item in
                tabButton(item, showsTitle: showsTitles)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func tabButton(_ item: AppearanceEditorTab, showsTitle: Bool) -> some View {
        let isSelected = tab == item
        let isInUse = item.isInUse(settings: store.settings, oshiID: editingOshiID)
        return Button {
            tab = item
        } label: {
            VStack(spacing: 3) {
                Image(systemName: item.systemImage)
                    .font(.system(size: 18))
                    .frame(height: 22)
                if showsTitle {
                    Text(item.title)
                        .font(theme.typography.text(.caption, weight: isSelected ? .bold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .foregroundStyle((isSelected ? theme.palette.onBrandContainer : theme.palette.onSurfaceVariant).color)
            .frame(maxWidth: .infinity, minHeight: showsTitle ? 52 : 44)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(theme.palette.brandContainer.color)
                }
            }
            // 使っているタブには右上に点を付ける
            .overlay(alignment: .topTrailing) {
                if isInUse {
                    Circle()
                        .fill(theme.palette.brand.color)
                        .frame(width: 7, height: 7)
                        .padding(.top, 7)
                        .padding(.trailing, 10)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
        .accessibilityValue(isInUse ? Text("使用中") : Text(verbatim: ""))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("appearance.tab.\(item.rawValue)")
        .accessibilityShowsLargeContentViewer {
            Label(item.title, systemImage: item.systemImage)
        }
        // タブの文字は大きくしすぎず、長押しで大きく表示する（中身の設定は文字の大きさに合わせる）
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    // MARK: - Plus の案内

    /// いちばん下に添える Plus の案内。Plus でない人には試着できること（枠で囲む）、Plus の人には効いていることを伝える。
    /// アプリアイコンは、ホームと予定の詳細ではなくホーム画面に効くので、「アイコン」のタブでは文を替える。
    /// カードの見た目はホームだけに効くので、「カード」のタブでも文を替える。
    @ViewBuilder private var plusNote: some View {
        if isPlusUnlocked {
            Group {
                if tab == .icon {
                    Text("選んだ色が、ホーム画面のアイコンになります")
                } else if tab == .card {
                    Text("選んだ見た目が、ホームのカードに効いています")
                } else {
                    Text("ホームと予定の詳細に、着せ替えが効いています")
                }
            }
            .font(theme.typography.text(.footnote))
            .foregroundStyle(theme.palette.onSurfaceVariant.color)
            .padding(.top, 4)
        } else {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "sparkles")
                    .foregroundStyle(theme.palette.brand.color)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("着せ替えは Plus で使えます")
                        .font(theme.typography.text(.footnote, weight: .bold))
                        .foregroundStyle(theme.palette.onSurface.color)
                    Group {
                        if tab == .icon {
                            Text("Plus でなくても、色を選んで見本で試せます。Plus にすると、ホーム画面のアイコンが替わります")
                        } else if tab == .card {
                            Text("Plus でなくても、見た目を選んで見本で試せます。Plus にすると、ホームのカードに映ります")
                        } else {
                            Text("Plus でなくても、写真を選んで試着し、保存しておけます。Plus にすると、ホームと予定の詳細に映ります")
                        }
                    }
                    .font(theme.typography.text(.caption))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(theme.palette.surfaceContainer.color, in: RoundedRectangle(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(theme.palette.outlineVariant.color)
            }
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - 地

    /// 見本の右に置くときの、板のまわりの余白。
    private static let panelMargins = EdgeInsets(top: 12, leading: 0, bottom: 16, trailing: 16)

    /// トレーの地。カードの地の色で、細い線で縁取る。見本の下に置くときは上の角を丸め、下の安全領域の外まで敷く。
    /// 見本の右に置くときは、角の丸い板にする。
    @ViewBuilder private var ground: some View {
        switch arrangement {
        case .pinnedTop:
            let shape = UnevenRoundedRectangle(topLeadingRadius: Self.cornerRadius, topTrailingRadius: Self.cornerRadius)
            shape
                .fill(theme.palette.surface.color)
                .overlay {
                    shape.strokeBorder(theme.palette.outlineVariant.color)
                }
                .shadow(color: .black.opacity(0.18), radius: 12, y: -4)
                // 左右と下の線は画面の外に出す
                .padding(.horizontal, -1)
                .padding(.bottom, -1)
                .ignoresSafeArea(edges: .bottom)
        case .sideBySide:
            let shape = RoundedRectangle(cornerRadius: Self.panelCornerRadius)
            shape
                .fill(theme.palette.surface.color)
                .overlay {
                    shape.strokeBorder(theme.palette.outlineVariant.color)
                }
                .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
        }
    }
}

#Preview("トレー（Plus でない）") {
    @Previewable @State var tab = AppearanceEditorTab.background
    @Previewable @State var oshiID: Oshi.ID?
    AppearanceEditorTray(
        oshis: [Oshi(name: "ミナト", color: .navy), Oshi(name: "LUMINA", color: .pink)],
        arrangement: .pinnedTop,
        showsOshiBand: false,
        editingOshiID: $oshiID,
        tab: $tab,
        isImportingPhoto: .constant(false),
        isExpanded: .constant(false)
    )
    .frame(height: 360)
    .frame(maxHeight: .infinity, alignment: .bottom)
    .environment(AppearanceStore.volatile(
        suiteName: "jp.shilokuma.OshiCon.PreviewAppearance",
        directory: FileManager.default.temporaryDirectory.appending(path: "PreviewAppearancePhotos", directoryHint: .isDirectory)
    ))
}

#Preview("トレー（右に置く）") {
    @Previewable @State var tab = AppearanceEditorTab.decoration
    @Previewable @State var oshiID: Oshi.ID?
    AppearanceEditorTray(
        oshis: [Oshi(name: "ミナト", color: .navy), Oshi(name: "LUMINA", color: .pink)],
        arrangement: .sideBySide,
        showsOshiBand: true,
        editingOshiID: $oshiID,
        tab: $tab,
        isImportingPhoto: .constant(false),
        isExpanded: .constant(false)
    )
    .frame(width: 520, height: 640)
    .environment(\.isPlusUnlocked, true)
    .environment(AppearanceStore.volatile(
        suiteName: "jp.shilokuma.OshiCon.PreviewAppearance",
        directory: FileManager.default.temporaryDirectory.appending(path: "PreviewAppearancePhotos", directoryHint: .isDirectory)
    ))
}

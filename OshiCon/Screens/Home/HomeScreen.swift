//
//  HomeScreen.swift
//  OshiCon
//

import SwiftData
import SwiftUI

/// ホーム。推しかラベルで絞り込み、先頭の予定のカードと、これからの予定・終わった予定を出す。
/// 1 分ごと（分の変わり目）に今日を確かめ、日付が変わったら数え直す。
struct HomeScreen: View {
    /// ウィジェットの ＋ から予定の追加のシートを開くまで待つ時間。ほかのシートが閉じる動きが終わるのを待つ。
    private static let sheetPresentationDelay = Duration.milliseconds(450)

    @Query private var storedEvents: [StoredEvent]
    @Query(sort: OshiConStore.oshiOrder)
    private var storedOshis: [StoredOshi]
    @Query(sort: OshiConStore.labelOrder)
    private var storedLabels: [StoredOshiLabel]
    @AppStorage(AppStorageKey.showsPastEvents) private var showsPastEvents = false
    @State private var filter = OshiEventFilter.all
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appTheme) private var theme
    @Environment(AppearanceStore.self) private var appearance
    @Environment(\.isPlusUnlocked) private var isPlusUnlocked
    @State private var isAddingEvent = false
    /// 予定の追加のシートが実際に出ている（開こうとしても出せなかったときと分ける）。
    @State private var isAddEventSheetVisible = false

    var body: some View {
        // 推しで絞り込んでいるときは、その推しの背景の写真とステッカーの置き方があればそれを使う（無ければ共通のもの）。
        // ラベルで絞り込んでいるときは画面の推しを決めないので、共通のものを使う
        let rendering = appearance.rendering(isPlusUnlocked: isPlusUnlocked, oshiID: filter.selectedOshiID, screen: .home)
        TimelineView(.everyMinute) { context in
            content(makeContent(now: context.date))
        }
        // 背景の写真・推しの丸い写真の飾り・ステッカーの上では、地の上に直接描く案内の後ろに板を敷く（`appearanceTextPlate()`）。
        // 見出しはリボンの札で、自分の地を持つので板は敷かない
        .environment(\.isOverAppearancePhoto, rendering.drawsPhotosOnGround)
        // Plus の着せ替えのカードの見た目（先頭の予定のカード・一覧のカード）。Plus でなければ推し色のまま
        .environment(\.appearanceCardStyle, rendering.card)
        .appearanceUITestMarker(AppearanceUITestMarker.homeIdentifier, rendering: rendering, includesCard: true)
        // Plus の着せ替え（背景の写真・推しの丸い写真の飾り・ステッカー）。Plus でなければテーマの地のまま。購入・解約・期限切れ・絞り込みでその場で切り替わる。
        // 透かすカード（ガラス・一覧のカード）は、この地をカードの後ろに映す
        .appearanceHomeBackground(
            rendering: rendering,
            oshis: storedOshis.map(OshiConStore.oshi(from:)),
            photos: appearance.photos,
            ignoresSafeArea: true
        )
        // 画面の名前（VoiceOver・iPad の戻り先）として残し、バーには出さない（Discussion #148 の Q1・Q3）。
        // 大きいタイトルの帯も無くし、先頭のカードを上に詰める
        .navigationTitle("推し活カウントダウン")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(removing: Self.hiddenToolbarTitle)
        .toolbar {
            if #unavailable(iOS 26.0) {
                // iOS 17 は `toolbar(removing: .title)` が無いので、見えない要素でタイトルの文字を置き換える。
                // iOS 18 の iPad では、右の列の最初の画面を推し・設定に替えた後もバーのタイトルが外れたまま残る（#361）ので、iOS 18 も同じく置き換える
                ToolbarItem(placement: .principal) {
                    Color.clear
                        .frame(width: 1, height: 1)
                        .accessibilityHidden(true)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("予定を追加", systemImage: "plus", action: presentAddEvent)
                    .accessibilityIdentifier("home.addEvent")
            }
        }
        // 選んでいた推し・ラベルが削除されたら（ラベルの推しがいなくなったときも）「すべて」に戻す。
        // 中身（`HomeContent`）だけでなく、絞り込みの選択肢・背景の写真・予定の追加で選んでおく推しも合わせる
        .onChange(of: filterOptions, initial: true) { _, options in
            filter = filter.validated(oshis: options.oshis, labels: options.labels)
        }
        // ウィジェットのリンクで画面を切り替えるときは、予定の追加のシートを閉じる（予定の追加のリンクのときは開いたまま）
        .onChange(of: router.sheetDismissal) { _, dismissal in
            if !dismissal.keepsAddEvent {
                isAddingEvent = false
            }
        }
        // ウィジェットの ＋ の要求を受け取る。ホームを新しく作ったとき（iPad でほかの項目から移ったとき）も受け取る
        .onChange(of: router.pendingAddEvent, initial: true) {
            guard router.pendingAddEvent else {
                return
            }
            router.pendingAddEvent = false
            guard !isAddEventSheetVisible else {
                return
            }
            Task {
                // ほかの画面のシートが閉じきるのを待ってから開く（閉じている途中に出すと出せない）
                try? await Task.sleep(for: Self.sheetPresentationDelay)
                presentAddEvent()
            }
        }
        .sheet(isPresented: $isAddingEvent) {
            // 推しで絞り込んでいるときはその推し、ラベルで絞り込んでいるときはそのラベルのいちばん上の推しを選んでおく
            EventEditorScreen(event: nil, preselectedOshiID: filter.preselectedOshiID(oshis: storedOshis.map(OshiConStore.oshi(from:))))
                .onAppear {
                    isAddEventSheetVisible = true
                }
                .onDisappear {
                    isAddEventSheetVisible = false
                }
        }
    }

    /// バーから外すタイトル。iOS 26 から外す。それより前は外さず、`.principal` の見えない要素で置き換える
    /// （iOS 17 には無い。iOS 18 の iPad の右の列では、推し・設定に替えた後もタイトルが外れたまま残る。#361）。
    private static var hiddenToolbarTitle: ToolbarDefaultItemKind? {
        if #available(iOS 26.0, *) {
            return .title
        }
        return nil
    }

    /// 予定の追加のシートを開く。ほかのシートと重なって開けずに残っていたら、一度戻してから開き直す。
    private func presentAddEvent() {
        guard !isAddEventSheetVisible else {
            return
        }
        guard isAddingEvent else {
            isAddingEvent = true
            return
        }
        isAddingEvent = false
        Task {
            try? await Task.sleep(for: .milliseconds(50))
            isAddingEvent = true
        }
    }

    private func makeContent(now: Date) -> HomeContent {
        // 端末のタイムゾーンを変えたときも、次の分の変わり目からその日付で数える
        let calendar = Calendar.autoupdatingCurrent
        return HomeContent(
            events: storedEvents.compactMap(OshiConStore.event(from:)),
            oshis: storedOshis.map(OshiConStore.oshi(from:)),
            labels: storedLabels.map(OshiConStore.label(from:)),
            filter: filter,
            showsPastEvents: showsPastEvents,
            today: CalendarDay(now, calendar: calendar)
        )
    }

    /// 絞り込みの選択肢（推しと、推しの付いたラベル）。変わったら、選んでいたものが残っているかを確かめる。
    private var filterOptions: FilterOptions {
        let oshis = storedOshis.map(OshiConStore.oshi(from:))
        return FilterOptions(oshis: oshis, labels: HomeContent.filterLabels(storedLabels.map(OshiConStore.label(from:)), oshis: oshis))
    }

    /// 絞り込みの選択肢。
    private struct FilterOptions: Equatable {
        let oshis: [Oshi]
        let labels: [OshiLabel]
    }

    @ViewBuilder private func content(_ content: HomeContent) -> some View {
        if content.emptyState == .noEvents {
            ContentUnavailableView {
                Label("まだ予定がありません", systemImage: "calendar.badge.plus")
            } description: {
                Text("ライブ・誕生日・発売日を登録すると、その日まであと何日かを数えます。")
            } actions: {
                Button("予定を追加", action: presentAddEvent)
                .buttonStyle(.borderedProminent)
                .font(theme.typography.text(.headline, weight: .bold))
            }
            .appearanceBlockPlate()
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // 絞り込みの帯は列の外に置き、画面の幅いっぱいまで左右にスクロールさせる（はじめの位置は列にそろえる）
                    if !content.oshis.isEmpty {
                        OshiFilterBar(
                            oshis: content.oshis,
                            labels: content.labels,
                            selection: $filter,
                            caption: content.filterCaption,
                            column: .home
                        )
                    }
                    VStack(alignment: .leading, spacing: 24) {
                        if let message = filteredEmptyMessage(content.emptyState) {
                            Text(message)
                                .foregroundStyle(theme.palette.onSurfaceVariant.color)
                                .appearanceTextPlate()
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 40)
                        } else {
                            sections(content)
                        }
                    }
                    // 広い画面でも読みやすい幅に収める
                    .homeColumn()
                }
                .padding(.vertical, 8)
                // 予定が増える・消える・絞り込みやピン留めで入れ替わるときに、カードと行を短く出入りさせる
                .animation(AppMotion.animation(for: cardMotion), value: content)
            }
        }
    }

    /// 絞り込んだ推し・ラベルの予定が無いときの案内。ほかのときは nil。
    private func filteredEmptyMessage(_ emptyState: HomeContent.EmptyState?) -> LocalizedStringKey? {
        switch emptyState {
        case .noEventsForOshi:
            "この推しの予定はまだありません"
        case .noEventsForLabel:
            "このラベルの推しの予定はまだありません"
        case .noEvents, nil:
            nil
        }
    }

    @ViewBuilder private func sections(_ content: HomeContent) -> some View {
        if let featured = content.featured {
            NavigationLink(value: HomeRoute.eventDetail(featured.id)) {
                FeaturedEventCard(item: featured)
            }
            .buttonStyle(.plain)
            // 読み上げはリンク（ボタン）そのものに付け、中の文字を別々に読ませない
            .accessibilityLabel(featured.featuredAccessibilityLabel)
            // UI テスト（App Store 用スクリーンショット）は言語によらずこの ID で探す
            .accessibilityIdentifier("home.featuredEvent")
            // 先頭の予定が別の予定に替わったら、入れ替わりとして出入りさせる
            .id(featured.id)
            .transition(AppMotion.transition(for: cardMotion))
        }
        HomeSection(title: "これからの予定") {
            if content.upcoming.isEmpty {
                Text("これからの予定はありません")
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                rows(content.upcoming)
            }
        }
        if !content.past.isEmpty {
            HomeSection(title: "終わった予定") {
                rows(content.past)
            }
        }
    }

    private func rows(_ items: [HomeContent.Item]) -> some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            if index > 0 {
                Divider()
                    .padding(.leading, 68)
            }
            NavigationLink(value: HomeRoute.eventDetail(item.id)) {
                HomeEventRow(item: item)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.accessibilityLabel)
            .accessibilityIdentifier("home.eventRow")
            .transition(AppMotion.transition(for: cardMotion))
        }
    }

    private var cardMotion: AppMotion.Style {
        AppMotion.style(for: .homeCards, reduceMotion: reduceMotion)
    }
}

/// ホームの見出しつきのまとまり。見出しはリボンの札（`RibbonLabel`）で、中身はカードの地に並べる。
/// Plus の着せ替えで一覧のカードを透かしているとき（`\.appearanceCardStyle`）は、カードの地を透かし（`TranslucentListGround`）、縁取りを外の線だけにする。
struct HomeSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: () -> Content

    @Environment(\.appTheme) private var theme
    @Environment(\.appearanceCardStyle) private var cardStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // リボンの札は自分の地（アクセント）を持つので、着せ替えの背景の写真・飾りの上でも板（`appearanceTextPlate()`）を敷かない。
            // 見出しの前の印（テーマのハート）は、札の中に札の文字の色で置く
            RibbonLabel(title: Text(title), systemImage: theme.decoration.headingOrnament.symbolName)
                .accessibilityAddTraits(.isHeader)
            let shape = RoundedRectangle(cornerRadius: theme.shape.section)
            VStack(spacing: 0) {
                content()
            }
            .background {
                if cardStyle.isListTranslucent {
                    TranslucentListGround(transparency: cardStyle.transparency, shape: shape)
                } else {
                    shape.fill(theme.palette.surface.color)
                }
            }
            .appearanceCardBorder(shape, isSingleLine: cardStyle.isListTranslucent)
        }
    }
}

#Preview {
    NavigationStack {
        HomeScreen()
    }
    .environment(AppRouter())
    // 端末の設定に触れない着せ替えの設定
    .environment(AppearanceStore.volatile(
        suiteName: "jp.shilokuma.OshiCon.PreviewAppearance",
        directory: FileManager.default.temporaryDirectory.appending(path: "PreviewAppearancePhotos", directoryHint: .isDirectory)
    ))
    .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
}

//
//  StickerPlacementScreen.swift
//  OshiCon
//

import SwiftData
import SwiftUI

/// ステッカーを置く画面（Plus の着せ替え。1.5.0 のデザインのキャンバスの D1・D2）。全画面で開く。
///
/// - 実際の大きさの画面で、行き先（画面 × 共通・推しごと。上の切り替え）の地に、ステッカーを動かして置く（`StickerPlacementCanvas`）
/// - 中身（カード）は薄く出し、ステッカーが後ろに隠れる所が分かるようにする（目の印で消せる）
/// - ホームの上の端は、時刻の表示のための覆いで暗くなることを斜線で示す。予定の詳細の上の写真の帯は、ステッカーが映らないので斜線で示して置けない。
///   予定の詳細で地が見えるのは中身のカードの下なので、そこを点線で示す
/// - 下（予定の詳細では上）の棚から足す。棚の「作る」で作る画面を開き、「保存して置く」で作ったステッカーを足す。白いふち・影は選んだ 1 枚に効く。元に戻す・やり直し
/// - 「完了」で、変えた行き先だけを保存する。「キャンセル」では何も変えない
/// - Plus でない人も置いて保存できる（「試着中」の札。映るのは見本と全画面の試着だけ）
struct StickerPlacementScreen: View {
    /// 推しの一覧（行き先の切り替えと、薄く出す中身に使う）。
    let oshis: [Oshi]
    /// 棚のステッカーを押して開いたときは、そのステッカー（開いたらすぐ足す）。
    let addingSticker: ShelfSticker?

    @Environment(\.dismiss) private var dismiss
    @Environment(AppearanceStore.self) private var store
    @Environment(\.isPlusUnlocked) private var isPlusUnlocked
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var storedEvents: [StoredEvent]
    @AppStorage(AppStorageKey.stickerGestureHintShown) private var hasShownGestureHint = false

    @State private var draft: StickerPlacementDraft
    @State private var showsContent = true
    /// 出している短い案内。
    @State private var toast: Toast?
    /// 予定の詳細の中身のカードの下端（画面の座標）。
    @State private var detailCardBottom: CGFloat?
    @State private var hasAddedInitialSticker = false
    /// 棚の「作る」で、作る画面を開く。
    @State private var isMaking = false
    /// 画面の安全領域。バーと棚を並べる面（安全領域の中）で測り、画面いっぱいに敷く地と動かす面に渡す。
    @State private var safeAreaInsets = EdgeInsets()

    /// 画面の下（予定の詳細では上）に出す短い案内。
    enum Toast: Equatable {
        case limit
        case gestureHint
    }

    init(settings: AppearanceSettings, target: StickerPlacementTarget, oshis: [Oshi], addingSticker: ShelfSticker? = nil) {
        self.oshis = oshis
        self.addingSticker = addingSticker
        _draft = State(initialValue: StickerPlacementDraft(settings: settings, target: target))
    }

    private var target: StickerPlacementTarget {
        draft.target
    }

    var body: some View {
        // バーと棚は、安全領域の中に並べる（押せない透明の面の上下に重ねる）。
        // 地とステッカーを動かす面は、その後ろに画面いっぱい（安全領域の外まで）敷く。
        // バーと棚の位置を、画面いっぱいに広げる面の大きさや広げ方に頼らない（#400）
        Color.clear
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    topBar
                    infoRow
                    if target.screen == .eventDetail {
                        panel
                    }
                }
                .padding(.horizontal, 16)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: 10) {
                    if let toast {
                        toastView(toast)
                            .transition(.opacity)
                    }
                    if target.screen == .home {
                        panel
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            // 安全領域の幅は、外へ広げる前のここで測る（広げた面の中では 0 になる）
            .onGeometryChange(for: EdgeInsets.self) { proxy in
                proxy.safeAreaInsets
            } action: { insets in
                safeAreaInsets = insets
            }
            .background {
                stage
                    .ignoresSafeArea()
            }
            .background(theme.palette.background.color.ignoresSafeArea())
            .font(theme.typography.text(.body))
            .tint(theme.palette.brand.color)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: toast)
            .sensoryFeedback(.selection, trigger: draft.stickers.count)
            .onAppear(perform: addInitialSticker)
            // 「保存して置く」で作ったステッカーは、今の行き先に足す
            .stickerMaker(isPresented: $isMaking) { sticker, place in
                if place {
                    add(sticker)
                }
            }
            .task(id: toast) {
                guard toast != nil else {
                    return
                }
                try? await Task.sleep(for: .seconds(3))
                if !Task.isCancelled {
                    toast = nil
                }
            }
    }

    // MARK: - 地と中身

    /// 画面いっぱいに敷く、行き先の画面の地と中身・置けない所の斜線・ステッカーを動かす面・選んだステッカーの操作。
    /// 開く側が `ignoresSafeArea()` で画面の端まで広げるので、ここで測る大きさは画面全体になる。
    private var stage: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack(alignment: .topLeading) {
                StickerPlacementBackdrop(
                    screen: target.screen,
                    rendering: groundRendering,
                    oshis: oshis,
                    content: content,
                    showsContent: showsContent,
                    safeAreaInsets: safeAreaInsets,
                    onCardBottomChange: { detailCardBottom = $0 }
                )
                regions(size: size, insets: safeAreaInsets)
                StickerPlacementCanvas(draft: $draft, blockedTopHeight: blockedTopHeight)
                visibleAreaTag(size: size, insets: safeAreaInsets)
                if let selected = draft.selected {
                    StickerPlacementActionBar(
                        sticker: selected,
                        draft: $draft,
                        frame: AppearanceBackgroundLayout(containerSize: size).photoFrame,
                        containerSize: size,
                        safeAreaInsets: safeAreaInsets
                    )
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
    }

    /// 地に描くもの（ステッカーを除く）。Plus でなくても試着と同じく描く。
    private var groundRendering: AppearanceRendering {
        let full = AppearancePreview.rendering(settings: store.settings, oshiID: target.scope.oshiID)
        return AppearanceRendering(backgroundPhoto: full.backgroundPhoto, decoration: full.decoration, card: full.card)
    }

    /// 薄く出す中身（行き先の推しで絞り込んだホーム）。
    private var content: HomeContent {
        let now = Date()
        return AppearancePreview.content(
            events: storedEvents.compactMap(OshiConStore.event(from:)),
            oshis: oshis,
            selectedOshiID: target.scope.oshiID,
            today: CalendarDay(now, calendar: .autoupdatingCurrent),
            now: now
        )
    }

    /// 置けない所の高さ（上の端から。pt）。予定の詳細の上の写真が溶け始める所まで。
    private var blockedTopHeight: CGFloat {
        target.screen == .eventDetail ? EventDetailHeaderLayout.regular.fadeStart : 0
    }

    /// 斜線（ホームの上の端・予定の詳細の上の写真の帯）と、予定の詳細で地が見える所の点線。
    @ViewBuilder private func regions(size: CGSize, insets: EdgeInsets) -> some View {
        switch target.screen {
        case .home:
            StickerHatch()
                .frame(height: AppearanceBackgroundStyle.statusBarFadeHeight)
        case .eventDetail:
            StickerHatch(isBlocked: true)
                .frame(height: blockedTopHeight)
            if let bottom = detailCardBottom, bottom + 6 < size.height - insets.bottom {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 5]))
                    .foregroundStyle(theme.palette.brand.color)
                    .frame(width: size.width - 12, height: size.height - bottom - 12)
                    .offset(x: 6, y: bottom + 6)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    /// 予定の詳細で地が見える所（点線）の札。ステッカーに隠れないよう、動かす面の上に重ねる（押せない）。
    @ViewBuilder private func visibleAreaTag(size: CGSize, insets: EdgeInsets) -> some View {
        if target.screen == .eventDetail, let bottom = detailCardBottom, bottom + 6 < size.height - insets.bottom {
            StickerPlacementTag(systemImage: "eye", text: "仕上がりで見えるのはカードの下")
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 14)
                .offset(y: bottom - 8)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: - 上のバー

    private var topBar: some View {
        HStack(spacing: 8) {
            Button("キャンセル") {
                dismiss()
            }
            .buttonStyle(StickerBarButtonStyle())
            .accessibilityIdentifier("stickerPlacement.cancel")
            Spacer(minLength: 0)
            StickerPlacementTargetMenu(target: target, oshis: oshis) { newTarget in
                draft.switchTarget(to: newTarget)
            }
            Spacer(minLength: 0)
            Button("完了", action: save)
                .buttonStyle(StickerBarButtonStyle(isProminent: true))
                .accessibilityIdentifier("stickerPlacement.done")
        }
    }

    /// 斜線の意味・試着中の札・中身を薄く出すかの切り替え。
    private var infoRow: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                StickerPlacementTag(
                    systemImage: target.screen == .home ? "clock" : "nosign",
                    text: target.screen == .home ? "上の端は時刻の表示のため暗くなります" : "上の写真の帯には映らないので、置けません"
                )
                if !isPlusUnlocked {
                    StickerPlacementTag(systemImage: "arrow.clockwise", text: "試着中 · Plus にするとホームと予定の詳細に映ります")
                        .accessibilityIdentifier("stickerPlacement.tryOn")
                }
                if target.scope != .common, draft.stickers.isEmpty {
                    StickerPlacementTag(systemImage: "person.crop.circle", text: "この推しの画面では、置いたステッカーを共通の代わりに出します")
                }
            }
            Spacer(minLength: 0)
            Button {
                showsContent.toggle()
            } label: {
                Image(systemName: showsContent ? "eye" : "eye.slash")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(showsContent ? theme.palette.onBrand.color : theme.palette.onSurface.color)
                    .frame(width: 44, height: 44)
                    .background(showsContent ? theme.palette.brand.color : theme.palette.surface.color, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("中身を薄く出す"))
            .accessibilityAddTraits(showsContent ? .isSelected : [])
            .accessibilityIdentifier("stickerPlacement.showsContent")
        }
    }

    // MARK: - 棚と選んだステッカー

    private var panel: some View {
        StickerPlacementPanel(
            draft: $draft,
            shelf: store.stickerShelf,
            onMake: store.settings.isStickerShelfFull ? nil : { isMaking = true },
            onAdd: add
        )
    }

    private func add(_ sticker: ShelfSticker) {
        guard draft.add(sticker) else {
            toast = .limit
            return
        }
        if !hasShownGestureHint {
            hasShownGestureHint = true
            toast = .gestureHint
        }
    }

    private func addInitialSticker() {
        guard !hasAddedInitialSticker else {
            return
        }
        hasAddedInitialSticker = true
        if let addingSticker {
            add(addingSticker)
        }
    }

    private func toastView(_ toast: Toast) -> some View {
        HStack(spacing: 8) {
            switch toast {
            case .limit:
                Image(systemName: "exclamationmark.circle")
                Text("1 つの画面に置けるのは \(StickerPlacementRules.maxStickersPerTarget) 枚までです")
            case .gestureHint:
                Image(systemName: "hand.draw")
                Text("2 本指で、大きさと傾きを変えられます")
            }
        }
        .font(theme.typography.text(.footnote, weight: .bold))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.82), in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier("stickerPlacement.toast")
    }

    // MARK: - 保存

    private func save() {
        for (target, stickers) in draft.changedPlacements {
            store.setStickerPlacements(stickers, for: target)
        }
        dismiss()
    }
}

/// 置けない所・暗くなる所に重ねる斜線。押せず、読み上げない。
private struct StickerHatch: View {
    /// 置けない所か（置けない所は少し暗くする）。
    var isBlocked = false

    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 12
            var path = Path()
            var x = -size.height
            while x < size.width {
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += spacing
            }
            if isBlocked {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.4)))
            }
            context.stroke(path, with: .color(.white.opacity(0.35)), lineWidth: 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 置く画面の札（斜線の意味・試着中）。
struct StickerPlacementTag: View {
    let systemImage: String
    let text: LocalizedStringKey

    @Environment(\.appTheme) private var theme

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(theme.typography.text(.caption, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.8), in: Capsule())
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// 置く画面のバーのボタン（「キャンセル」「完了」）。
struct StickerBarButtonStyle: ButtonStyle {
    var isProminent = false

    @Environment(\.appTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(theme.typography.text(.subheadline, weight: .bold))
            .foregroundStyle(isProminent ? theme.palette.onBrand.color : theme.palette.onSurface.color)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(isProminent ? theme.palette.brand.color : theme.palette.surface.color, in: Capsule())
            .overlay(Capsule().strokeBorder(theme.palette.outlineVariant.color, lineWidth: isProminent ? 0 : 0.5))
            .opacity(configuration.isPressed ? 0.7 : (isEnabled ? 1 : 0.4))
    }
}

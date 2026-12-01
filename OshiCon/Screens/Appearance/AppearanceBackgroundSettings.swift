//
//  AppearanceBackgroundSettings.swift
//  OshiCon
//

import PhotosUI
import SwiftUI

/// 着せ替えの画面（`AppearanceSettingsScreen`）の「背景」のタブの中身。設定のトレー（`AppearanceEditorTray`）に置く。
///
/// - 背景の ON/OFF、写真を選ぶ・変える・外す（`PhotosPicker` → 縦長の枠の調整画面 `PhotoCropScreen`）、暗幕の濃さとぼかしの強さ（スライダー）
/// - 写真は「共通」と推しごとに選べる。どの推しの写真を変えるかは、画面の上の推しの帯（`AppearanceOshiBand`）で選ぶ（「すべて」なら共通）。
///   選んでいる推しの写真の小さな見本と名前（`ミナトの背景`・`共通の背景`）を置き、その写真を選ぶ・変える・外す
/// - 背景の ON/OFF と暗幕・ぼかしは全員共通（推しを選んでいても、すべての推しの画面に効く）
/// - 写真を選び直したら背景を ON にする。背景が OFF のときもスライダーの値は見せ、押せなくする
/// - Plus でない人も写真と設定を保存できる（`AppearanceStore`）
///
/// UI テストでは、起動引数 `-useTestPhoto`（`LaunchOptions.usesTestPhoto`）で `PhotosPicker` の代わりに生成した画像を選ぶボタンにする。
struct AppearanceBackgroundSettings: View {
    /// 登録した推し（推しの並び）。推しがいなければ、共通の写真だけを選ぶ。
    let oshis: [Oshi]
    /// 写真を変える推し（推しの帯で選んでいる推し。「すべて」なら nil で、共通の写真）。
    let oshiID: Oshi.ID?
    /// 写真を読んでいる・取り込んでいる間は true。画面はその間、推しの帯を替えさせない（取り込む先の推しを変えない）。
    @Binding var isImporting: Bool

    @Environment(AppearanceStore.self) private var store
    @Environment(\.appTheme) private var theme
    @Environment(\.displayScale) private var displayScale

    @State private var selectedItem: PhotosPickerItem?
    /// 写真を読んでいる・取り込んでいる間は true（続けて選ばせない）。
    @State private var isLoading = false
    @State private var failure: Failure?
    /// 調整画面で調整中の写真。nil なら調整画面を出していない。
    @State private var cropping: PendingBackgroundCrop?

    /// 調整画面で描く写真の長辺の上限（画素）。パノラマなどで大きくなりすぎないようにする。
    private let cropDisplayMaxLongSide = 4_096

    private enum Failure {
        /// 選んだ写真を読めなかった。
        case load
        /// 取り込んだ写真を保存できなかった。
        case save
    }

    /// 選んでいる推し（「すべて」なら共通）の写真のファイル名。無ければ nil。
    private var photoFileName: String? {
        store.settings.backgroundPhotoFileName(for: oshiID)
    }

    /// 選んでいる推し（「すべて」なら共通）に写真があるか。
    private var hasPhoto: Bool {
        photoFileName != nil
    }

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: $store.isBackgroundEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("背景に写真を敷く")
                    Text("ON/OFF と暗幕・ぼかしは全員共通です")
                        .font(theme.typography.text(.footnote))
                        .foregroundStyle(theme.palette.onSurfaceVariant.color)
                }
            }
            .accessibilityIdentifier("appearance.backgroundToggle")
            photoSummary
            photoButtons
            if let failure {
                Group {
                    switch failure {
                    case .load:
                        Text("写真を読み込めませんでした")
                    case .save:
                        Text("保存できませんでした")
                    }
                }
                .font(theme.typography.text(.footnote))
                .foregroundStyle(theme.palette.destructive.color)
            }
            Group {
                AppearanceSlider(
                    title: "暗幕の濃さ",
                    value: $store.backgroundScrim,
                    range: AppearanceBackgroundStyle.scrimRange,
                    minimumLabel: "薄い",
                    maximumLabel: "濃い",
                    identifier: "appearance.backgroundScrim"
                )
                AppearanceSlider(
                    title: "ぼかしの強さ",
                    value: $store.backgroundBlur,
                    range: AppearanceBackgroundStyle.blurRange,
                    minimumLabel: "なし",
                    maximumLabel: "強い",
                    identifier: "appearance.backgroundBlur"
                )
            }
            // 背景が OFF でも値は残し、見せておく（ON にしたときの見た目が分かるように）
            .disabled(!store.isBackgroundEnabled)
            Text("ホームと予定の詳細の地に、暗幕とぼかしを掛けて敷きます。暗幕を薄く、ぼかしを弱くするほど、写真がはっきり見えます")
                .font(theme.typography.text(.footnote))
                .foregroundStyle(theme.palette.onSurfaceVariant.color)
        }
        .task(id: selectedItem) {
            guard let selectedItem else {
                return
            }
            isLoading = true
            // 読んでいる間は推しの帯を替えられないので、選んだときの推しに取り込む
            let target = oshiID
            await load(data: try? await selectedItem.loadTransferable(type: Data.self), for: target)
            // 選んだ写真を戻し、読み込めなかった同じ写真をもう一度選んでも読み直せるようにする
            self.selectedItem = nil
        }
        .fullScreenCover(item: $cropping) { pending in
            PhotoCropScreen(
                image: pending.source.image,
                initialCrop: pending.source.initialCrop(aspectRatio: PhotoCrop.backgroundAspectRatio),
                shape: .roundedRectangle,
                onCancel: {
                    cropping = nil
                },
                onDone: { crop in
                    cropping = nil
                    // Task が動き出す前に立て、閉じるアニメーションの間に選び直させない
                    isLoading = true
                    Task {
                        await apply(pending.data, crop: crop, for: pending.oshiID)
                    }
                }
            )
        }
        // 読んでいる・取り込んでいる間は、画面に推しの帯を替えさせない
        .onChange(of: isLoading, initial: true) { _, loading in
            isImporting = loading
        }
        // 取り込んでいる間にタブを替えたら（この View が外れたら）、推しの帯を戻す（取り込む先の推しは選んだときのまま）
        .onDisappear {
            isImporting = false
        }
        // 推しの帯で推しを替えたら、前の推しの失敗の文を消す
        .onChange(of: oshiID) {
            failure = nil
        }
    }

    // MARK: - 選んでいる推しの写真

    /// 推しの帯で選んでいる推し（「すべて」なら共通）の写真の小さな見本と、名前（`ミナトの背景`・`共通の背景`）、どこに敷くか。
    private var photoSummary: some View {
        HStack(alignment: .center, spacing: 12) {
            AppearanceBackgroundThumbnail(fileName: photoFileName, photos: store.photos)
            VStack(alignment: .leading, spacing: 2) {
                summaryTitle
                    .font(theme.typography.text(.subheadline, weight: .bold))
                    .foregroundStyle(theme.palette.onSurface.color)
                if !oshis.isEmpty {
                    Group {
                        if oshiID == nil {
                            Text("共通の写真は、推しで絞り込んでいないホームと、写真を選んでいない推しの画面に敷きます")
                        } else {
                            Text("この推しで絞り込んだホームと、この推しの予定の詳細・シェアのカードに敷きます。選んでいなければ、共通の写真を敷きます")
                        }
                    }
                    .font(theme.typography.text(.footnote))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(hasPhoto ? Text("背景の写真あり") : Text("背景の写真なし"))
        .accessibilityIdentifier("appearance.backgroundPhoto")
    }

    private var summaryTitle: Text {
        if oshis.isEmpty {
            return Text("背景の写真")
        }
        if let name = oshis.first(where: { $0.id == oshiID })?.name {
            return Text("\(name)の背景")
        }
        return Text("共通の背景")
    }

    // MARK: - 写真を選ぶ・外す

    /// 「写真を選ぶ／写真を変える」と「写真を外す」。横に並べて収まらないとき（長い訳・大きな文字）は縦に並べる。
    private var photoButtons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                selectButton
                removeButton
            }
            VStack(alignment: .leading, spacing: 8) {
                selectButton
                removeButton
            }
        }
    }

    private var selectButton: some View {
        Group {
            if LaunchOptions.usesTestPhoto {
                // UI テストでは、写真ライブラリの代わりに生成した画像を選ぶ
                Button {
                    isLoading = true
                    let target = oshiID
                    Task {
                        await load(data: PhotoCropPreviewImage.pngData(), for: target)
                    }
                } label: {
                    selectButtonLabel
                }
            } else {
                PhotosPicker(selection: $selectedItem, matching: .images) {
                    selectButtonLabel
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("appearance.selectPhoto")
        .disabled(isLoading)
    }

    private var selectButtonLabel: some View {
        HStack(spacing: 6) {
            if isLoading {
                ProgressView()
            } else {
                Image(systemName: "photo.on.rectangle")
            }
            Text(hasPhoto ? "写真を変える" : "写真を選ぶ")
                .lineLimit(1)
        }
        .font(theme.typography.text(.subheadline, weight: .bold))
        .foregroundStyle(theme.palette.brand.color)
        .modifier(AppearanceTrayButtonShape(borderColor: theme.palette.brand.color))
    }

    @ViewBuilder private var removeButton: some View {
        if hasPhoto {
            Button(role: .destructive) {
                failure = nil
                store.removeBackgroundPhoto(for: oshiID)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "trash")
                    Text("写真を外す")
                        .lineLimit(1)
                }
                .font(theme.typography.text(.subheadline))
                .foregroundStyle(theme.palette.destructive.color)
                .modifier(AppearanceTrayButtonShape(borderColor: theme.palette.outlineVariant.color))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("appearance.removePhoto")
            .disabled(isLoading)
        }
    }

    // MARK: - 写真の取り込み

    /// 写真のデータ（選んだ写真、または UI テストで生成した画像）を調整画面で描ける大きさに読み、縦長の枠の調整画面を出す。
    /// `oshiID` は取り込む先の推し（共通なら nil）。
    private func load(data: Data?, for oshiID: Oshi.ID?) async {
        isLoading = true
        failure = nil
        defer {
            isLoading = false
        }
        guard let data else {
            failure = .load
            return
        }
        let source = await store.photos.cropSource(
            data: data,
            shortSidePixels: AppearancePreview.cropDisplayShortSidePixels(displayScale: displayScale),
            maxLongSidePixels: cropDisplayMaxLongSide
        )
        // 読んでいる間に画面を離れて（タブを替えて）`.task(id: selectedItem)` が取り消されたら出さない
        guard !Task.isCancelled else {
            return
        }
        guard let source else {
            failure = .load
            return
        }
        cropping = PendingBackgroundCrop(data: data, source: source, oshiID: oshiID)
    }

    /// 調整画面の「完了」。縦長に切り抜いて取り込み、推し `oshiID`（共通なら nil）の背景の写真を差し替える（前の写真は消える）。
    /// 選び直した写真がすぐ見本に映るよう、背景を OFF にしていたら ON にする。
    private func apply(_ data: Data, crop: PhotoCrop, for oshiID: Oshi.ID?) async {
        // 取り込んでいる間にタブを替えても（この View が外れても）設定を書けるよう、先にストアを引いておく
        let store = store
        failure = nil
        defer {
            isLoading = false
        }
        do {
            guard try await store.replaceBackgroundPhoto(data, crop: crop, for: oshiID) else {
                failure = .load
                return
            }
            store.isBackgroundEnabled = true
        } catch {
            failure = .save
        }
    }
}

/// 設定のトレーのボタンの形（細い線のカプセル。押せる高さは 44pt）。
struct AppearanceTrayButtonShape: ViewModifier {
    let borderColor: Color

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .overlay {
                Capsule()
                    .strokeBorder(borderColor)
            }
            .contentShape(Capsule())
    }
}

/// 調整画面で調整中の背景の写真。写真ごとに id を変え、調整画面を作り直す。
private struct PendingBackgroundCrop: Identifiable {
    let id = UUID()
    let data: Data
    let source: PhotoCropSource
    /// 取り込む先の推し（共通なら nil）。
    let oshiID: Oshi.ID?
}

/// 「背景」のタブの、選んでいる推し（「すべて」なら共通）の背景の写真の小さな見本。縦長（背景の写真の枠の比）で、写真が無ければ ＋。
private struct AppearanceBackgroundThumbnail: View {
    /// 写真のファイル名。無ければ nil。
    let fileName: String?
    /// 背景の写真の置き場所（`AppearanceStore.photos`）。
    let photos: OshiPhotoLibrary

    @Environment(\.appTheme) private var theme
    @Environment(\.displayScale) private var displayScale
    /// 見本の幅（pt）。文字の大きさの設定に合わせて広げる。高さは背景の写真の枠の比から決まる。
    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 34
    @State private var thumbnail: CGImage?

    private static let cornerRadius: CGFloat = 8

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)
        let height = width / PhotoCrop.backgroundAspectRatio
        shape
            .fill(theme.palette.surfaceContainer.color)
            .overlay {
                if fileName != nil, let thumbnail {
                    Image(decorative: thumbnail, scale: 1)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.palette.onSurfaceVariant.color)
                }
            }
            .frame(width: width, height: height)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    (fileName == nil ? theme.palette.outlineVariant : theme.palette.brand).color,
                    lineWidth: fileName == nil ? 1 : 1.5
                )
            }
            .accessibilityHidden(true)
            // 写真を差し替えたら（推しの帯で推しを替えたら）読み直す。縦長の写真を見本の高さで覆う大きさに縮めて読む
            .task(id: fileName) {
                guard let fileName else {
                    thumbnail = nil
                    return
                }
                let pixels = Int((height * displayScale).rounded(.up))
                let image = await photos.loadImage(fileName: fileName, maxPixelLength: max(pixels, 1))
                guard !Task.isCancelled else {
                    return
                }
                thumbnail = image
            }
    }
}

#Preview("背景") {
    @Previewable @State var isImporting = false
    let oshis = [Oshi(name: "ミナト", color: .navy), Oshi(name: "LUMINA", color: .pink)]
    AppearanceBackgroundSettings(oshis: oshis, oshiID: oshis[0].id, isImporting: $isImporting)
        .padding()
        .environment(AppearanceStore.volatile(
            suiteName: "jp.shilokuma.OshiCon.PreviewAppearance",
            directory: FileManager.default.temporaryDirectory.appending(path: "PreviewAppearancePhotos", directoryHint: .isDirectory)
        ))
}

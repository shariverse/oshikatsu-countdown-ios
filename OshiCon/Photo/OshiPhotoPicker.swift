//
//  OshiPhotoPicker.swift
//  OshiCon
//

import PhotosUI
import SwiftUI

/// 推しの登録・編集で写真を選ぶ部品。今の写真を丸く出し、写真とその下のボタンを、写真の操作の 1 つの入口にまとめる（#399）。
///
/// - 写真が無いとき: 写真かその下の「写真を選ぶ」を押すと、すぐ OS の写真の選択画面を開く
/// - 写真があるとき: 写真かその下の「写真を編集」を押すと、メニュー（「写真を変える」「位置を調整」と、区切りの下に削除の色の「写真を外す」）を開く。
///   外す操作は、ほかの操作と取り違えないよう、メニューの区切りの下に置く
/// - 写真を外したら、保存するまでは「写真を元に戻す」で外す前の写真（選んだばかりの写真なら、その写真と範囲）に戻せる
/// - 写真の右下に印（写真が無ければカメラ、あればえんぴつ）を付け、写真を押せることを示す。印と下向きの山形は読み上げない
///
/// `PhotosPicker` は写真ライブラリへのアクセスの許可が要らない（選んだ写真だけを受け取る）。メニューの項目から開くので、`photosPicker(isPresented:)` で出す。
/// 写真を描くアバターは `avatar` で渡す（推しの登録・編集の画面で `OshiAvatar` を渡す）。写真が無ければ nil を渡す（推し色の丸と頭文字）。大きさは 2 つ目の引数で渡す。
/// 選んだ写真を読んでいる間は `isLoading` を true にする（読み終わる前に保存させないため）。
/// 写真を読めたら調整画面（`PhotoCropScreen`）を全画面で出し、「完了」で切り抜いた見た目のプレビューと範囲つきの差し替えにする。
/// 「やめる」では何も変えない（前の写真・プレビュー・`photoChange` のまま）。
/// UI テストでは、起動引数 `-useTestPhoto`（`LaunchOptions.usesTestPhoto`）で、写真の選択画面の代わりに生成した画像を選ぶ。
/// 「位置を調整」では今の写真から調整画面を開き直す。保存してある写真はその JPEG を元に切り抜き直し（狭める調整だけになる）、
/// 選んだばかりの写真は、元の選んだ写真と前の範囲から開き直す。
struct OshiPhotoPicker<Avatar: View>: View {
    /// 保存してある写真のファイル名。
    let currentPhotoFileName: String?
    @Binding var photoChange: PhotoChange
    @Binding var isLoading: Bool
    var photos = OshiPhotoLibrary.shared
    @ViewBuilder var avatar: (_ photo: Image?, _ size: CGFloat) -> Avatar

    @State private var isPicking = false
    @State private var selectedItem: PhotosPickerItem?
    @State private var preview: Image?
    @State private var loadFailed = false
    /// 外す前の写真。保存するまで「写真を元に戻す」で戻せる。nil なら外していない（または戻した・選び直した）。
    @State private var removedPhoto: RemovedPhoto?
    /// 調整画面で調整中の写真。nil なら調整画面を出していない。
    @State private var cropping: PendingCrop?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.appTheme) private var theme

    private let avatarSize: CGFloat = 112
    /// 写真の右下の印の大きさ（pt）。写真の大きさに合わせて固定し、ダイナミックタイプで変えない。
    private let badgeSize: CGFloat = 32
    /// 調整画面で描く写真の短い辺（pt）。枠の上限（`PhotoCropLayout.maximumFrameSide`）の枠を、拡大なしで引き伸ばさずに描ける大きさ。
    private var cropDisplayShortSide: Int {
        Int(PhotoCropLayout.maximumFrameSide * displayScale)
    }
    /// 調整画面で描く写真の長辺の上限（画素）。パノラマなどで大きくなりすぎないようにする。
    private let cropDisplayMaxLongSide = 4_096

    private var hasPhoto: Bool {
        switch photoChange {
        case .keep:
            currentPhotoFileName != nil
        case .remove:
            false
        case .replace:
            true
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            entry
                .disabled(isLoading)
            if removedPhoto != nil {
                Button(action: restoreRemovedPhoto) {
                    // Form の行の `Label` は印と文字の間が広いので、詰めて並べる
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.uturn.backward")
                            .accessibilityHidden(true)
                        Text("写真を元に戻す")
                    }
                    .font(theme.typography.text(.footnote, weight: .bold))
                    .foregroundStyle(theme.palette.brand.color)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .disabled(isLoading)
            }
            if loadFailed {
                Text("写真を読み込めませんでした")
                    .font(theme.typography.text(.footnote))
                    .foregroundStyle(theme.palette.destructive.color)
            }
        }
        // Form・List の行の中で、行のどこを押しても全部のボタンが動かないよう、ボタンを押せる範囲をそれぞれの見た目に限る
        .buttonStyle(.borderless)
        .photosPicker(isPresented: $isPicking, selection: $selectedItem, matching: .images)
        .task(id: currentPhotoFileName) {
            await loadCurrentPhoto()
        }
        .task(id: selectedItem) {
            guard let selectedItem else {
                return
            }
            await load(selectedItem)
            // 選んだ写真を戻し、読み込めなかった同じ写真をもう一度選んでも読み直せるようにする
            self.selectedItem = nil
        }
        .fullScreenCover(item: $cropping) { pending in
            PhotoCropScreen(
                image: pending.source.image,
                initialCrop: pending.initialCrop ?? pending.source.initialCrop,
                onCancel: {
                    cropping = nil
                },
                onDone: { crop in
                    cropping = nil
                    // 保存してある写真から開いて何も変えずに「完了」したら、書き直さない（JPEG の画質を落とさない）
                    if pending.isSavedPhoto, crop.isUnchanged(from: pending.source.initialCrop) {
                        return
                    }
                    // Task が動き出す前に立て、閉じるアニメーションの間に保存させない
                    isLoading = true
                    Task {
                        await apply(pending.data, crop: crop)
                    }
                }
            )
        }
    }

    // MARK: - 入口

    /// 写真の操作の入口。写真が無ければ写真の選択画面を開くボタン、あればメニュー。どちらも写真とその下のボタンをまとめて 1 つの要素にする。
    @ViewBuilder private var entry: some View {
        if hasPhoto {
            Menu {
                Button(action: pickPhoto) {
                    Label("写真を変える", systemImage: "photo.on.rectangle")
                }
                Button(action: startReadjusting) {
                    Label("位置を調整", systemImage: "crop")
                }
                // 外す操作は、ほかの操作と取り違えないよう区切りの下に置く
                Divider()
                Button(role: .destructive, action: removePhoto) {
                    Label("写真を外す", systemImage: "trash")
                }
            } label: {
                entryLabel(title: "写真を編集", badgeSystemImage: "pencil", isMenu: true)
            }
            // 項目の並びを、メニューが上下どちらに開いても変えない
            .menuOrder(.fixed)
        } else {
            Button(action: pickPhoto) {
                entryLabel(title: "写真を選ぶ", badgeSystemImage: "camera.fill", isMenu: false)
            }
        }
    }

    /// 写真（右下に印）と、その下のボタンの見た目。写真が無いときは「足す」ことを点線の枠で、メニューを開くときは下向きの山形で示す。
    private func entryLabel(title: LocalizedStringKey, badgeSystemImage: String, isMenu: Bool) -> some View {
        VStack(spacing: 12) {
            avatar(hasPhoto ? preview : nil, avatarSize)
                .frame(width: avatarSize, height: avatarSize)
                .overlay {
                    if isLoading {
                        ProgressView()
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    badge(systemImage: badgeSystemImage)
                }
                .accessibilityHidden(true)
            HStack(spacing: 4) {
                Text(title)
                if isMenu {
                    // 文字の大きさに合わせて大きくする
                    Image(systemName: "chevron.down")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                }
            }
            .font(theme.typography.text(.subheadline, weight: .bold))
            .foregroundStyle(theme.palette.brand.color)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(minHeight: 36)
            .overlay {
                Capsule()
                    .strokeBorder(theme.palette.brand.color, style: StrokeStyle(lineWidth: 1.5, dash: isMenu ? [] : [4, 3]))
            }
        }
        .contentShape(Rectangle())
    }

    /// 写真の右下の印。写真の縁から少し離れて見えるよう、画面の地の色で縁取る。
    private func badge(systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(theme.palette.onBrand.color)
            .frame(width: badgeSize, height: badgeSize)
            .background(theme.palette.brand.color, in: Circle())
            .padding(3)
            .background(theme.palette.background.color, in: Circle())
            .offset(x: 4, y: 4)
    }

    // MARK: - 操作

    /// 「写真を選ぶ」「写真を変える」。写真の選択画面を開く（UI テストでは生成した画像を選ぶ）。
    private func pickPhoto() {
        if LaunchOptions.usesTestPhoto {
            isLoading = true
            Task {
                await load(data: PhotoCropPreviewImage.pngData())
            }
        } else {
            isPicking = true
        }
    }

    /// 「位置を調整」。
    private func startReadjusting() {
        // Task が動き出す前に立て、続けて押しても 1 回だけ開く
        isLoading = true
        Task {
            await readjust()
        }
    }

    /// 「写真を外す」。保存するまで「写真を元に戻す」で戻せるよう、外す前の写真を残す。
    private func removePhoto() {
        removedPhoto = RemovedPhoto(change: photoChange, preview: preview)
        selectedItem = nil
        preview = nil
        loadFailed = false
        photoChange = .remove
    }

    /// 「写真を元に戻す」。外す前の写真（保存してある写真、または選んだばかりの写真と範囲）に戻す。
    private func restoreRemovedPhoto() {
        guard let removedPhoto else {
            return
        }
        self.removedPhoto = nil
        photoChange = removedPhoto.change
        preview = removedPhoto.preview
        if preview == nil {
            // 保存してある写真を読み終える前に外していたら、読み直す
            Task {
                await loadCurrentPhoto()
            }
        }
    }

    // MARK: - 読み込みと調整

    private func loadCurrentPhoto() async {
        guard case .keep = photoChange, let currentPhotoFileName else {
            return
        }
        let pixels = Int(avatarSize * 3)
        let image = await photos.loadImage(fileName: currentPhotoFileName, maxPixelLength: pixels)
        // 読んでいる間に写真を選び直していたら、選んだ写真のプレビューを残す
        guard case .keep = photoChange, let image else {
            return
        }
        preview = Image(decorative: image, scale: 1)
    }

    /// 選んだ写真を読み、調整画面を出す。プレビューと `photoChange` は「完了」まで変えない。
    private func load(_ item: PhotosPickerItem) async {
        isLoading = true
        defer {
            isLoading = false
        }
        await load(data: try? await item.loadTransferable(type: Data.self))
    }

    /// 写真のデータ（選んだ写真、または UI テストで生成した画像）を読み、調整画面を出す。
    private func load(data: Data?) async {
        isLoading = true
        loadFailed = false
        defer {
            isLoading = false
        }
        guard let data else {
            loadFailed = true
            return
        }
        await openCropScreen(data: data, initialCrop: nil)
    }

    /// 今の写真から調整画面を開き直す。選んだばかりの写真なら元の写真と前の範囲から、保存してある写真ならその JPEG から開く。
    private func readjust() async {
        isLoading = true
        loadFailed = false
        defer {
            isLoading = false
        }
        switch photoChange {
        case let .replace(data, crop):
            await openCropScreen(data: data, initialCrop: crop)
        case .keep:
            guard let currentPhotoFileName, let data = await photos.photoData(fileName: currentPhotoFileName) else {
                loadFailed = true
                return
            }
            await openCropScreen(data: data, initialCrop: nil, isSavedPhoto: true)
        case .remove:
            return
        }
    }

    /// 写真を調整画面で描ける大きさに読み、調整画面を出す。`initialCrop` が無ければ写真全体から始める。
    private func openCropScreen(data: Data, initialCrop: PhotoCrop?, isSavedPhoto: Bool = false) async {
        let source = await photos.cropSource(data: data, shortSidePixels: cropDisplayShortSide, maxLongSidePixels: cropDisplayMaxLongSide)
        // 読んでいる間に画面を離れて `.task(id: selectedItem)` が取り消されたら出さない（「位置を調整」の Task は取り消されないので効かない。
        // 画面が消えていれば調整画面は出ない）
        guard !Task.isCancelled else {
            return
        }
        guard let source else {
            loadFailed = true
            return
        }
        cropping = PendingCrop(data: data, source: source, initialCrop: initialCrop, isSavedPhoto: isSavedPhoto)
    }

    /// 調整画面の「完了」。切り抜いた見た目のプレビューを出し、範囲つきの差し替えにする。
    private func apply(_ data: Data, crop: PhotoCrop) async {
        loadFailed = false
        defer {
            isLoading = false
        }
        guard let image = await photos.croppedPreviewImage(data: data, crop: crop, maxPixelLength: Int(avatarSize * 3)) else {
            loadFailed = true
            return
        }
        preview = Image(decorative: image, scale: 1)
        photoChange = .replace(data, crop: crop)
        // 選び直したら、外す前の写真には戻さない
        removedPhoto = nil
    }
}

/// 外す前の写真（「写真を元に戻す」で戻す）。
private struct RemovedPhoto {
    let change: PhotoChange
    let preview: Image?
}

/// 調整画面で調整中の写真。写真ごとに id を変え、調整画面を作り直す（前の写真の範囲を引き継がない）。
private struct PendingCrop: Identifiable {
    let id = UUID()
    let data: Data
    let source: PhotoCropSource
    /// 開いたときの範囲。nil なら写真全体（`source.initialCrop`）。
    let initialCrop: PhotoCrop?
    /// 保存してある写真から開いたか（何も変えずに「完了」したら書き直さない）。
    let isSavedPhoto: Bool
}

#Preview {
    @Previewable @State var change = PhotoChange.keep
    @Previewable @State var isLoading = false
    OshiPhotoPicker(currentPhotoFileName: nil, photoChange: $change, isLoading: $isLoading) { photo, size in
        OshiAvatar(name: "ミナト", color: .pink, photo: photo, size: size)
    }
    .padding()
}

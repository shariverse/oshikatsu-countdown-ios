//
//  StickerMakerScreen.swift
//  OshiCon
//

import PhotosUI
import SwiftUI

/// ステッカーを作る画面（Plus の着せ替え。1.5.0 のデザインのキャンバスの C1〜C6）。写真を選んだら全画面で開く。
///
/// 手順は 3 つ（切り抜く → 手直し → 仕上げ）で、上に出す（`StickerMakerSteps`）。
/// - 切り抜く: 写真を選ぶとすぐ自動で切り抜く（C1）。被写体が複数なら選ぶ（C2）。切り抜けなければ、写真を選び直すかブラシで塗って作る（C6）
/// - 手直し: 消す・戻すのブラシ・太さ・2 本指で拡大・元に戻す・やり直し・自動の形に戻す・地（C3・C4）
/// - 仕上げ: 明るい地と暗い地の見本と、白いふち・影（C5）。「保存して置く」「保存して一覧に足すだけ」
///
/// 読み上げでは、ブラシは使えないので、自動で切り抜いた形のまま（被写体ごとのボタンで選び）仕上げに進める。
struct StickerMakerScreen: View {
    /// 選んだ写真のデータ。
    let photoData: Data
    /// 保存したとき。`place` が true なら、置く画面を開く。
    let onSaved: (_ sticker: ShelfSticker, _ place: Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppearanceStore.self) private var store
    @Environment(\.appTheme) private var theme
    @State private var model = StickerMakerModel()
    @State private var selectedItem: PhotosPickerItem?
    @State private var isPickingPhoto = false
    @State private var saveFailed = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                StickerMakerSteps(current: model.phase.step)
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .background(theme.palette.background.color.ignoresSafeArea())
            .navigationTitle("ステッカーを作る")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .font(theme.typography.text(.body))
        .tint(theme.palette.brand.color)
        .task(id: photoData) {
            await model.load(data: photoData)
        }
        .photosPicker(isPresented: $isPickingPhoto, selection: $selectedItem, matching: .images)
        .task(id: selectedItem) {
            guard let selectedItem else {
                return
            }
            if let data = try? await selectedItem.loadTransferable(type: Data.self) {
                await model.load(data: data)
            }
            self.selectedItem = nil
        }
        .alert("保存できませんでした", isPresented: $saveFailed) {
            Button("閉じる", role: .cancel) {}
        }
    }

    // MARK: - 手順ごとの中身

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .detecting:
            StickerDetectingView(photo: model.photo, onRepick: repickPhoto)
        case .selecting:
            StickerSubjectSelectionView(model: model)
        case .failed:
            StickerFailedView(photo: model.photo, canBrush: model.source != nil, onRepick: repickPhoto) {
                model.startBrushOnly()
            }
        case .editing:
            StickerEditingView(model: model)
        case .finishing:
            StickerFinishingView(model: model, onSave: save)
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if model.phase == .finishing {
                Button("手直しに戻る", systemImage: "chevron.backward") {
                    model.backToEditing()
                }
                .accessibilityIdentifier("stickerMaker.back")
            } else {
                Button("キャンセル") {
                    dismiss()
                }
                .accessibilityIdentifier("stickerMaker.cancel")
            }
        }
        if model.phase == .editing {
            ToolbarItemGroup(placement: .principal) {
                HStack(spacing: 8) {
                    Button("取り消す", systemImage: "arrow.uturn.backward") {
                        model.undo()
                    }
                    .disabled(!(model.editor?.canUndo ?? false))
                    .accessibilityIdentifier("stickerMaker.undo")
                    Button("やり直す", systemImage: "arrow.uturn.forward") {
                        model.redo()
                    }
                    .disabled(!(model.editor?.canRedo ?? false))
                    .accessibilityIdentifier("stickerMaker.redo")
                }
                .labelStyle(.iconOnly)
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            if model.phase != .finishing {
                Button("次へ", action: next)
                    .fontWeight(.bold)
                    .disabled(!canGoNext)
                    .accessibilityIdentifier("stickerMaker.next")
            }
        }
    }

    private var canGoNext: Bool {
        switch model.phase {
        case .selecting:
            model.selectedCount > 0
        case .editing:
            model.canFinish && !model.isWorking
        case .detecting, .failed, .finishing:
            false
        }
    }

    private func next() {
        switch model.phase {
        case .selecting:
            model.startEditing()
        case .editing:
            Task {
                await model.finish()
            }
        case .detecting, .failed, .finishing:
            break
        }
    }

    private func repickPhoto() {
        if LaunchOptions.usesTestPhoto {
            // UI テストでは、写真ライブラリの代わりに生成した画像を選び直す
            guard let data = PhotoCropPreviewImage.pngData() else {
                return
            }
            Task {
                await model.load(data: data)
            }
        } else {
            isPickingPhoto = true
        }
    }

    private func save(place: Bool) {
        Task {
            do {
                guard let sticker = try await model.save(to: store) else {
                    saveFailed = true
                    return
                }
                onSaved(sticker, place)
                dismiss()
            } catch {
                saveFailed = true
            }
        }
    }
}

/// 作る画面の上の手順（1 切り抜く・2 手直し・3 仕上げ）。
struct StickerMakerSteps: View {
    let current: Int

    @Environment(\.appTheme) private var theme

    private let titles: [LocalizedStringKey] = ["切り抜く", "手直し", "仕上げ"]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                if index > 0 {
                    Capsule()
                        .fill(index < current ? theme.palette.brand.color : theme.palette.outlineVariant.color)
                        .frame(width: 18, height: 2)
                }
                step(number: index + 1, title: title)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("手順 \(current) / 3"))
        .accessibilityValue(Text(titles[min(max(current - 1, 0), titles.count - 1)]))
        .accessibilityIdentifier("stickerMaker.steps")
    }

    private func step(number: Int, title: LocalizedStringKey) -> some View {
        let isCurrent = number == current
        let isDone = number < current
        return HStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(isCurrent || isDone ? theme.palette.brand.color : theme.palette.surfaceContainer.color)
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                } else {
                    Text(verbatim: "\(number)")
                        .font(theme.typography.numeral(size: 11, weight: .bold, relativeTo: .caption2))
                }
            }
            .foregroundStyle(isCurrent || isDone ? theme.palette.onBrand.color : theme.palette.onSurfaceVariant.color)
            .frame(width: 20, height: 20)
            Text(title)
                .font(theme.typography.text(.caption, weight: isCurrent ? .bold : .regular))
                .foregroundStyle(isCurrent ? theme.palette.onSurface.color : theme.palette.onSurfaceVariant.color)
                .lineLimit(1)
        }
    }
}

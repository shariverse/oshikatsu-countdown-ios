//
//  OshiEditorScreen.swift
//  OshiCon
//

import SwiftData
import SwiftUI

/// 推しの登録・編集のシート。写真・名前・推し色を入れて保存する。編集のときだけ削除を置く。
/// 保存・削除の途中は閉じられないようにし、失敗したら知らせて入力を残す（もう一度押せる）。
/// `onboarding` を渡すと、初回の導線の 1 歩目として出す（シートとして閉じず、保存したら `onSaved` を呼ぶ）。
struct OshiEditorScreen: View {
    /// 編集する推し。新しく登録するときは nil。
    let oshi: Oshi?
    var onboarding: OnboardingStep?
    /// 保存したあと、シートを閉じる前に呼ぶ。
    var onSaved: (Oshi) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appTheme) private var theme
    /// 推しを削除したら、着せ替えのその推しの背景の写真も消す。
    @Environment(AppearanceStore.self) private var appearance
    @State private var form: OshiForm
    /// 新しく登録するときの id。保存に失敗してやり直しても同じ推しとして保存する。
    @State private var newOshiID = UUID()
    @State private var photoChange = PhotoChange.keep
    @State private var isLoadingPhoto = false
    @State private var isBusy = false
    @State private var failureMessage: String?
    /// 無料で登録できる人数に達していて、保存できなかった（シートを開いた後に Plus が切れたときなど）。
    @State private var reachedRegistrationLimit = false
    /// 新しく登録するときに、無料で登録できる人数を確かめる（`OshiEditing.save`）。
    @Environment(\.isPlusUnlocked) private var isPlusUnlocked
    /// 保存が成功したときの触覚。
    @Environment(\.haptic) private var haptic
    @State private var deleteRequest: DeleteRequest?

    /// 削除の確認に出す中身。
    private struct DeleteRequest {
        let oshi: Oshi
        let eventCount: Int
    }

    init(oshi: Oshi?, onboarding: OnboardingStep? = nil, onSaved: @escaping (Oshi) -> Void = { _ in }) {
        self.oshi = oshi
        self.onboarding = onboarding
        self.onSaved = onSaved
        _form = State(initialValue: OshiForm(oshi: oshi))
    }

    var body: some View {
        NavigationStack {
            Form {
                if let onboarding {
                    OnboardingHeading(step: onboarding)
                }
                photoSection
                nameSection
                Section {
                    OshiColorPicker(selection: $form.color)
                        .padding(.vertical, 4)
                } header: {
                    Text("推し色（メンバーカラー）")
                } footer: {
                    Text("写真と推し色はこの端末の中だけに保存されます")
                }
                .themeRowBackground()
                if oshi != nil {
                    Section {
                        Button("推しを削除", role: .destructive, action: requestDelete)
                            .frame(maxWidth: .infinity)
                    }
                    .themeRowBackground()
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.palette.background.color)
            .disabled(isBusy)
            .navigationTitle(onboarding?.title ?? (oshi == nil ? String(localized: "推しを登録") : String(localized: "推しを編集")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .safeAreaInset(edge: .bottom) {
                if let onboarding {
                    OnboardingPrimaryButton(
                        title: onboarding.primaryActionTitle,
                        isEnabled: form.canSave && !isLoadingPhoto && !isBusy,
                        action: startSaving
                    )
                }
            }
        }
        .font(theme.typography.text(.body))
        .tint(theme.palette.brand.color)
        .interactiveDismissDisabled(isBusy)
        .alert(
            failureMessage ?? "",
            isPresented: Binding { failureMessage != nil } set: { if !$0 { failureMessage = nil } }
        ) {
            Button("閉じる", role: .cancel) {}
        }
        // 入力は残す。シートの上に課金画面のシートは重ねられないので、課金画面は推しの一覧の「推しを登録」から開く
        .oshiRegistrationLimitAlert(isPresented: $reachedRegistrationLimit, offersPlus: false)
        .alert(
            deleteRequest.map { OshiForm.deleteTitle(name: $0.oshi.name) } ?? "",
            isPresented: Binding { deleteRequest != nil } set: { if !$0 { deleteRequest = nil } },
            presenting: deleteRequest
        ) { request in
            Button("削除", role: .destructive) {
                delete(request.oshi)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { request in
            Text(OshiForm.deleteMessage(eventCount: request.eventCount))
        }
    }

    private var photoSection: some View {
        Section {
            OshiPhotoPicker(
                currentPhotoFileName: oshi?.photoFileName,
                photoChange: $photoChange,
                isLoading: $isLoadingPhoto
            ) { photo in
                OshiAvatar(name: form.name, color: form.color, photo: photo, size: 96)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .listRowBackground(Color.clear)
    }

    private var nameSection: some View {
        Section {
            TextField("推しの名前", text: $form.name)
                .submitLabel(.done)
        } header: {
            Text("推しの名前")
        } footer: {
            InputLengthFooter(field: .oshiName, text: form.name)
        }
        .themeRowBackground()
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if let onboarding {
            ToolbarItem(placement: .topBarTrailing) {
                Button("あとで", action: onboarding.onSkip)
                    .disabled(isBusy)
            }
        } else {
            ToolbarItem(placement: .cancellationAction) {
                Button("キャンセル") {
                    dismiss()
                }
                .disabled(isBusy)
            }
            ToolbarItem(placement: .confirmationAction) {
                if isBusy {
                    ProgressView()
                } else {
                    Button("保存", action: startSaving)
                        .fontWeight(.bold)
                        .disabled(!form.canSave || isLoadingPhoto)
                }
            }
        }
    }

    private func startSaving() {
        // Task が走り出す前に立て、続けて押しても 1 回だけ保存する
        isBusy = true
        Task {
            await save()
        }
    }

    private func save() async {
        defer {
            isBusy = false
        }
        let editing = OshiEditing(store: OshiConStore(context: modelContext))
        do {
            guard let saved = try await editing.save(
                current: oshi,
                name: form.name,
                color: form.color,
                photoChange: photoChange,
                now: .now,
                newOshiID: newOshiID,
                isPlusUnlocked: isPlusUnlocked
            ) else {
                return
            }
            haptic(.saved)
            onSaved(saved)
            if onboarding == nil {
                dismiss()
            }
        } catch is OshiRegistrationLimit.Reached {
            reachedRegistrationLimit = true
        } catch {
            failureMessage = String(localized: "保存できませんでした")
        }
    }

    private func requestDelete() {
        guard let oshi else {
            return
        }
        do {
            let eventCount = try OshiConStore(context: modelContext).eventCount(oshiID: oshi.id)
            deleteRequest = DeleteRequest(oshi: oshi, eventCount: eventCount)
        } catch {
            // 一緒に消える件数を出せないまま消させない
            failureMessage = String(localized: "削除できませんでした")
        }
    }

    private func delete(_ oshi: Oshi) {
        isBusy = true
        defer {
            isBusy = false
        }
        do {
            // 着せ替えのその推しの背景の写真と設定も消す
            try OshiEditing(store: OshiConStore(context: modelContext), appearance: appearance).delete(oshiID: oshi.id)
            dismiss()
        } catch {
            failureMessage = String(localized: "削除できませんでした")
        }
    }
}

/// Preview で使う、端末の設定に触れない着せ替えの設定。
private enum OshiEditorPreview {
    static func appearance() -> AppearanceStore {
        AppearanceStore.volatile(
            suiteName: "jp.shilokuma.OshiCon.PreviewAppearance",
            directory: FileManager.default.temporaryDirectory.appending(path: "PreviewAppearancePhotos", directoryHint: .isDirectory)
        )
    }
}

#Preview("登録") {
    OshiEditorScreen(oshi: nil)
        .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
        .environment(OshiEditorPreview.appearance())
}

#Preview("初回の導線") {
    OshiEditorScreen(oshi: nil, onboarding: .oshi {})
        .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
        .environment(OshiEditorPreview.appearance())
}

#Preview("編集") {
    OshiEditorScreen(oshi: Oshi(name: "ミナト", color: .navy))
        .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
        .environment(OshiEditorPreview.appearance())
}

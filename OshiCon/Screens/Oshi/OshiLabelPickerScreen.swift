//
//  OshiLabelPickerScreen.swift
//  OshiCon
//

import SwiftData
import SwiftUI

/// ラベルを選ぶシート（推しの編集・登録の「ラベルを付ける」から開く）。ラベルの並びの順に、今付いている人数を添えて並べ、いくつでも選べる。
/// 名前を入れて「作って付ける」で新しいラベルを作って選ぶ。同じ名前のラベル（`OshiLabelName`）があれば、作らずにそのラベルを選ぶ（ボタンは「付ける」）。
/// 選んだラベルは「完了」で推しの編集に返し、推しの編集の「保存」で確定する（どちらの「キャンセル」でも推しのラベルは元のまま）。作ったラベルは、その場でストアに残る。
/// 下の「ラベルを管理」から、名前を変える・削除する・並べ替える（`OshiLabelManageScreen`）。
struct OshiLabelPickerScreen: View {
    /// ラベルを付ける推しの名前（見出しに出す）。登録の途中で名前がまだ無ければ空。
    let oshiName: String
    /// 「完了」で、選んだラベルを返す（削除されたラベルは除く）。
    let onDone: (Set<OshiLabel.ID>) -> Void

    @Query(sort: OshiConStore.labelOrder)
    private var storedLabels: [StoredOshiLabel]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appTheme) private var theme
    @State private var selection: Set<OshiLabel.ID>
    @State private var newName = ""
    @State private var failureMessage: String?

    init(oshiName: String, selection: Set<OshiLabel.ID>, onDone: @escaping (Set<OshiLabel.ID>) -> Void) {
        self.oshiName = oshiName
        self.onDone = onDone
        _selection = State(initialValue: selection)
    }

    var body: some View {
        NavigationStack {
            Form {
                if !storedLabels.isEmpty {
                    Section {
                        ForEach(storedLabels) { stored in
                            row(OshiConStore.label(from: stored), memberCount: stored.oshis.count)
                        }
                    } header: {
                        Text(caption)
                    }
                    .themeRowBackground()
                }
                newLabelSection
                Section {
                    NavigationLink {
                        OshiLabelManageScreen()
                    } label: {
                        Label("ラベルを管理", systemImage: "list.bullet")
                    }
                    .accessibilityIdentifier("labelPicker.manage")
                } footer: {
                    Text("名前を変える・削除する・並べ替える")
                }
                .themeRowBackground()
            }
            .scrollContentBackground(.hidden)
            .background(theme.palette.background.color)
            .navigationTitle("ラベルを付ける")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") {
                        let existing = Set(storedLabels.map(\.id))
                        onDone(selection.intersection(existing))
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .accessibilityIdentifier("labelPicker.done")
                }
            }
        }
        .font(theme.typography.text(.body))
        .tint(theme.palette.brand.color)
        .alert(
            failureMessage ?? "",
            isPresented: Binding { failureMessage != nil } set: { if !$0 { failureMessage = nil } }
        ) {
            Button("閉じる", role: .cancel) {}
        }
    }

    /// 見出し（`ミナトに付けるラベル`）。名前がまだ無ければ `この推しに付けるラベル`。
    private var caption: String {
        let name = InputField.oshiName.normalized(oshiName)
        return name.isEmpty ? String(localized: "この推しに付けるラベル") : String(localized: "\(name)に付けるラベル")
    }

    /// ラベルの行。選んでいるかの丸・ラベルの札・今付いている人数。押すと選ぶ・外す。
    private func row(_ label: OshiLabel, memberCount: Int) -> some View {
        let isSelected = selection.contains(label.id)
        let count = OshiLabelText.memberCount(memberCount)
        return Button {
            if isSelected {
                selection.remove(label.id)
            } else {
                selection.insert(label.id)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle((isSelected ? theme.palette.brand : theme.palette.outlineVariant).color)
                    .accessibilityHidden(true)
                OshiLabelTag(name: label.name)
                Spacer(minLength: 8)
                Text(count)
                    .font(theme.typography.text(.subheadline))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                    .monospacedDigit()
                    .fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(EventText.joinedForSpeech([label.name, count]))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("labelPicker.row")
    }

    /// 新しいラベルの名前の欄と「作って付ける」。
    private var newLabelSection: some View {
        Section {
            HStack(spacing: 10) {
                TextField("ラベルの名前", text: $newName)
                    .submitLabel(.done)
                    .onSubmit(addLabel)
                    .accessibilityIdentifier("labelPicker.newName")
                Button(sameNameLabel == nil ? LocalizedStringKey("作って付ける") : LocalizedStringKey("付ける"), action: addLabel)
                    .buttonStyle(.borderedProminent)
                    .font(theme.typography.text(.subheadline, weight: .bold))
                    .disabled(!canAdd)
                    .accessibilityIdentifier("labelPicker.create")
            }
        } header: {
            Text("新しいラベル")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                InputLengthFooter(field: .oshiLabelName, text: newName)
                Text(OshiLabelPickerText.newLabelGuide)
            }
        }
        .themeRowBackground()
    }

    /// 入れた名前と同じ名前のラベル。無ければ nil。
    private var sameNameLabel: OshiLabel? {
        OshiLabelName.label(named: newName, in: storedLabels.map(OshiConStore.label(from:)))
    }

    /// 作って付けられるか。空白だけ・上限を超えるときは作れない。
    private var canAdd: Bool {
        InputField.oshiLabelName.isValid(newName) && !InputField.oshiLabelName.exceedsLimit(newName)
    }

    /// 入れた名前のラベルを作って選ぶ。同じ名前のラベルがあれば、作らずにそのラベルを選ぶ。
    private func addLabel() {
        guard canAdd else {
            return
        }
        do {
            let label = try OshiConStore(context: modelContext).addLabel(named: newName, now: .now)
            selection.insert(label.id)
            newName = ""
        } catch {
            failureMessage = String(localized: "保存できませんでした")
        }
    }
}

/// ラベルを選ぶシートの文言。
nonisolated enum OshiLabelPickerText {
    /// 新しいラベルの欄の下の案内（上限の文字数と、同じ名前を作れないこと）。
    static var newLabelGuide: String {
        newLabelGuide(locale: .app)
    }

    static func newLabelGuide(locale: Locale) -> String {
        let maxLength = InputField.oshiLabelName.maxLength
        return String(localized: LocalizedStringResource(
            "グループ名・ユニット名など。\(maxLength) 文字まで。同じ名前のラベルは作れません（前後の空白は除いて比べます）",
            locale: locale
        ))
    }
}

#Preview {
    OshiLabelPickerScreen(oshiName: "ミナト", selection: []) { _ in }
        .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
}

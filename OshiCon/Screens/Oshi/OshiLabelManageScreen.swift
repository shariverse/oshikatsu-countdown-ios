//
//  OshiLabelManageScreen.swift
//  OshiCon
//

import SwiftData
import SwiftUI

/// ラベルの管理。ラベルの並びの順に、ラベルの札・付けた推しの名前・人数を並べる。
/// 押すと名前を変え、スワイプで削除する（確認で外れる推しを伝える。推しと予定は消えない）。行をドラッグして並べ替え、
/// その順が推しの一覧の見出し・ホームの絞り込み・予定の入力の推しの選択肢の並びになる。読み上げでは行の操作「上に移動」「下に移動」「削除」でも操作できる。
/// 推しの一覧（ラベルの表示の「ラベルを編集」）と、ラベルを選ぶシート（`OshiLabelPickerScreen`）から開く。
struct OshiLabelManageScreen: View {
    @Query(sort: OshiConStore.labelOrder)
    private var storedLabels: [StoredOshiLabel]
    @Query(sort: OshiConStore.oshiOrder)
    private var storedOshis: [StoredOshi]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.appTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var nameEditor: NameEditor?
    @State private var draftName = ""
    @State private var deleteTarget: OshiLabel?
    @State private var failureMessage: String?

    /// 名前を入れる確認。
    private enum NameEditor {
        /// 新しいラベルを作る。
        case create
        /// ラベルの名前を変える。
        case rename(OshiLabel)
    }

    var body: some View {
        let labels = storedLabels.map(OshiConStore.label(from:))
        Group {
            if labels.isEmpty {
                emptyView
            } else {
                list(labels)
            }
        }
        .background(theme.palette.background.color.ignoresSafeArea())
        .navigationTitle("ラベル")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("ラベルを作る", systemImage: "plus") {
                    startEditing(.create)
                }
                .accessibilityIdentifier("labelManage.create")
            }
        }
        .alert(
            nameEditorTitle,
            isPresented: Binding { nameEditor != nil } set: { if !$0 { nameEditor = nil } },
            presenting: nameEditor
        ) { editor in
            TextField("ラベルの名前", text: $draftName)
                .accessibilityIdentifier("labelManage.nameField")
            Button("キャンセル", role: .cancel) {}
            Button("保存") {
                commit(editor)
            }
            .disabled(!canCommit)
        } message: { _ in
            Text(OshiLabelManageText.nameRule)
        }
        .confirmationDialog(
            deleteTarget.map { OshiForm.deleteTitle(name: $0.name) } ?? "",
            isPresented: Binding { deleteTarget != nil } set: { if !$0 { deleteTarget = nil } },
            titleVisibility: .visible,
            presenting: deleteTarget
        ) { label in
            Button("ラベルを削除", role: .destructive) {
                delete(label)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { label in
            Text(OshiLabelText.deleteMessage(removingFrom: members(of: label)))
        }
        .alert(
            failureMessage ?? "",
            isPresented: Binding { failureMessage != nil } set: { if !$0 { failureMessage = nil } }
        ) {
            Button("閉じる", role: .cancel) {}
        }
    }

    private func list(_ labels: [OshiLabel]) -> some View {
        List {
            Section {
                ForEach(Array(labels.enumerated()), id: \.element.id) { index, label in
                    row(label)
                        .accessibilityActions {
                            if index > 0 {
                                Button("上に移動") {
                                    move(from: IndexSet(integer: index), to: index - 1)
                                }
                            }
                            if index < labels.count - 1 {
                                Button("下に移動") {
                                    move(from: IndexSet(integer: index), to: index + 2)
                                }
                            }
                            Button("削除") {
                                deleteTarget = label
                            }
                        }
                }
                .onMove(perform: move)
            } footer: {
                Text("押すと名前を変えます。ドラッグして並べ替えると、推しの一覧の見出し・ホームの絞り込み・予定の入力の推しの選択肢もこの順になります。ラベルを削除しても、推しと予定は消えません")
            }
        }
        .scrollContentBackground(.hidden)
    }

    /// ラベルの行。札・付けた推しの名前・人数と、並べ替えの印。押すと名前を変える。とても大きな文字では、推しの名前と人数を札の下に回す。
    private func row(_ label: OshiLabel) -> some View {
        let members = members(of: label)
        let names = OshiLabelText.names(of: members)
        let count = OshiLabelText.memberCount(members.count)
        // `Button` にすると iOS 17 では長押しをボタンが受け取り、並べ替えのドラッグが始まらないので、押したときの動きは `onTapGesture` で付ける
        return HStack(spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    OshiLabelTag(name: label.name)
                    memberText(names: names, count: count)
                }
                Spacer(minLength: 0)
            } else {
                OshiLabelTag(name: label.name)
                Spacer(minLength: 8)
                memberText(names: names, count: count)
            }
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(theme.palette.onSurfaceVariant.color)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            startEditing(.rename(label))
        }
        .themeRowBackground()
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            // 役割を destructive にすると、確認の前に行が消える動きをするので、色だけ削除の色にする。
            // 白い文字を載せる塗りなので、ダークでも濃い赤（ライトの削除の文字の色）にする
            Button {
                deleteTarget = label
            } label: {
                Label("削除", systemImage: "trash")
            }
            .tint(theme.palette.destructive.light.color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(EventText.joinedForSpeech([label.name] + (members.isEmpty ? [] : [names]) + [count]))
        .accessibilityHint(Text("名前を変える"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            startEditing(.rename(label))
        }
        .accessibilityIdentifier("labelManage.row")
    }

    /// 付けた推しの名前と人数。
    private func memberText(names: String, count: String) -> some View {
        HStack(spacing: 8) {
            if !names.isEmpty {
                Text(names)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
            }
            Text(count)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .font(theme.typography.text(.subheadline))
        .foregroundStyle(theme.palette.onSurfaceVariant.color)
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("ラベルはまだありません", systemImage: "tag")
        } description: {
            Text("グループ名やユニット名のラベルを付けると、推しの一覧とホームでまとめて見られます。1 人にいくつでも付けられます")
        } actions: {
            Button("ラベルを作る") {
                startEditing(.create)
            }
            .buttonStyle(.borderedProminent)
            .font(theme.typography.text(.headline, weight: .bold))
        }
    }

    /// ラベルを付けた推し。推しの並びの順。
    private func members(of label: OshiLabel) -> [Oshi] {
        storedOshis.map(OshiConStore.oshi(from:)).filter { $0.labelIDs.contains(label.id) }
    }

    private var nameEditorTitle: String {
        switch nameEditor {
        case .create:
            String(localized: "ラベルを作る")
        case .rename, nil:
            String(localized: "ラベルの名前")
        }
    }

    /// 名前を保存できるか。空白だけ・上限を超えるときは保存できない。
    private var canCommit: Bool {
        InputField.oshiLabelName.isValid(draftName) && !InputField.oshiLabelName.exceedsLimit(draftName)
    }

    private func startEditing(_ editor: NameEditor) {
        if case let .rename(label) = editor {
            draftName = label.name
        } else {
            draftName = ""
        }
        nameEditor = editor
    }

    /// 名前を保存する。作るときに同じ名前のラベルがあれば、作らない（そのラベルが残る）。名前を変えるときにほかのラベルと同じ名前なら知らせる。
    private func commit(_ editor: NameEditor) {
        // 確認のボタンは押せなくしてあるが、押せる状態が追いつかないときのために、上限を超えた名前は知らせて保存しない
        if InputField.oshiLabelName.exceedsLimit(draftName) {
            failureMessage = String(localized: "\(InputField.oshiLabelName.maxLength) 文字までです")
            return
        }
        guard canCommit else {
            return
        }
        let store = OshiConStore(context: modelContext)
        do {
            switch editor {
            case .create:
                try store.addLabel(named: draftName, now: .now)
            case let .rename(label):
                try store.renameLabel(id: label.id, to: draftName)
            }
        } catch OshiLabelError.duplicateName {
            failureMessage = String(localized: "同じ名前のラベルがあります")
        } catch {
            failureMessage = String(localized: "保存できませんでした")
        }
    }

    /// ラベルを並べ替えて保存する。`destination` は `onMove` と同じく、動かす前の並びでの位置。
    private func move(from source: IndexSet, to destination: Int) {
        var ids = storedLabels.map(\.id)
        ids.move(fromOffsets: source, toOffset: destination)
        do {
            try OshiConStore(context: modelContext).reorderLabels(ids)
        } catch {
            // ストアが変更を取り消すので、並びは元に戻る
            failureMessage = String(localized: "保存できませんでした")
        }
    }

    private func delete(_ label: OshiLabel) {
        do {
            try OshiConStore(context: modelContext).deleteLabel(id: label.id)
        } catch {
            failureMessage = String(localized: "削除できませんでした")
        }
    }
}

/// ラベルの管理の文言。
nonisolated enum OshiLabelManageText {
    /// 名前を入れる確認の本文（上限の文字数と、同じ名前を作れないこと）。
    static var nameRule: String {
        nameRule(locale: .app)
    }

    static func nameRule(locale: Locale) -> String {
        let maxLength = InputField.oshiLabelName.maxLength
        return String(localized: LocalizedStringResource("\(maxLength) 文字まで。同じ名前のラベルは作れません", locale: locale))
    }
}

#Preview {
    NavigationStack {
        OshiLabelManageScreen()
    }
    .modelContainer(for: [StoredOshi.self, StoredEvent.self], inMemory: true)
}

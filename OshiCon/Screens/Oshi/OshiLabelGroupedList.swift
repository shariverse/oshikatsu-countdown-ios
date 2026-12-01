//
//  OshiLabelGroupedList.swift
//  OshiCon
//

import SwiftUI

/// 推しの一覧の見せ方。タイトルの下のセグメントで切り替え、最後に選んだほうを覚える（`AppStorageKey.oshiListGrouping`）。
enum OshiListGrouping: String, CaseIterable, Sendable {
    /// 順位の表示。1 位の推しを大きいカード、2 位からを行で並べる（並べ替えはこの表示で行う）。
    case rank
    /// ラベルの表示。ラベルごとの見出しで区切る（`OshiLabelGroupedList`）。
    case label
}

/// 推しの一覧のラベルの表示。ラベルの並びの順に見出し（ラベルの札と人数）で区切り、節の中は推しの並び（順位）の順に行で並べる。
/// ラベルを複数付けた推しはそれぞれの節に出し、ラベルの無い推しは最後の「ラベルなし」にまとめる（`OshiLabelSections`）。
/// 1 位の推しは大きいカードにせず、行の名前の横に王冠の印を付ける。どの推しにもラベルが無いときは、ラベルの付け方を案内する。
struct OshiLabelGroupedList: View {
    let content: OshiListContent
    let sections: OshiLabelSections
    /// 行を押したとき（推しの編集を開く）。
    let onSelect: (Oshi) -> Void

    @Environment(\.appTheme) private var theme

    var body: some View {
        let rowsByID = Dictionary(content.rows.map { ($0.id, $0) }) { first, _ in first }
        VStack(alignment: .leading, spacing: 14) {
            if !sections.hasLabeledSections {
                Text("グループ名やユニット名のラベルを付けると、推しの一覧とホームでまとめて見られます。1 人にいくつでも付けられます")
                    .font(theme.typography.text(.footnote))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                    .padding(.horizontal, 4)
                    .accessibilityIdentifier("oshiList.labelGuide")
            }
            ForEach(sections.sections) { section in
                VStack(alignment: .leading, spacing: 8) {
                    header(section)
                    rows(section.oshis.compactMap { rowsByID[$0.id] })
                }
            }
        }
    }

    /// 節の見出し。ラベルの札（ラベルの無い推しは「ラベルなし」）と人数。読み上げは見出しとして「舞台、ラベル、2 人」と読む。
    private func header(_ section: OshiLabelSections.Section) -> some View {
        HStack(spacing: 8) {
            if let label = section.label {
                OshiLabelTag(name: label.name)
            } else {
                Text("ラベルなし")
                    .font(theme.typography.text(.footnote, weight: .bold))
                    .foregroundStyle(theme.palette.onSurfaceVariant.color)
                    .padding(.leading, 4)
            }
            Text(OshiLabelText.memberCount(section.oshis.count))
                .font(theme.typography.text(.caption))
                .foregroundStyle(theme.palette.onSurfaceVariant.color)
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(OshiLabelText.sectionHeaderSpeech(label: section.label, memberCount: section.oshis.count))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("oshiList.labelSection")
    }

    /// 節の推しの行のまとまり。押すと編集を開く。読み上げはボタンそのものに付け、中の文字を別々に読ませない。
    private func rows(_ rows: [OshiListContent.Row]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    Divider()
                        .padding(.leading, 72)
                }
                Button {
                    onSelect(row.oshi)
                } label: {
                    OshiNextEventRow(row: row, showsCrown: row.rank == 1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.labeledAccessibilityLabel)
                .accessibilityHint(Text("編集する"))
                .accessibilityIdentifier("oshiList.row")
            }
        }
        .background(theme.palette.surface.color, in: RoundedRectangle(cornerRadius: theme.shape.section))
        .themeCardBorder(RoundedRectangle(cornerRadius: theme.shape.section))
    }
}

#Preview {
    let today = CalendarDay(Date(), calendar: .current)
    let stage = OshiLabel(name: "舞台")
    let voice = OshiLabel(name: "声優")
    let lumina = Oshi(name: "LUMINA", color: .pink)
    let minato = Oshi(name: "ミナト", color: .navy, labelIDs: [stage.id, voice.id])
    let ren = Oshi(name: "レン", color: .purple, labelIDs: [stage.id])
    let content = OshiListContent(oshis: [lumina, minato, ren], events: [], today: today)
    return ScrollView {
        OshiLabelGroupedList(
            content: content,
            sections: OshiLabelSections(oshis: [lumina, minato, ren], labels: [stage, voice])
        ) { _ in }
        .padding()
    }
}

//
//  OshiLabelTag.swift
//  OshiCon
//

import SwiftUI

/// ラベルの札。左をとがらせ、穴をあけた値札の形（`OshiLabelTagShape`）に、ラベルの名前を太字で出す。
/// ラベルは色を持たないので推し色は使わず、テーマのカードより一段濃い地（1 位の推しの推し色で染まる）に本文の色で出す。
/// とても大きな文字では 2 行まで折り返す。
struct OshiLabelTag: View {
    let name: String
    var textStyle: Font.TextStyle = .footnote

    @Environment(\.appTheme) private var theme
    @ScaledMetric(relativeTo: .footnote) private var pointWidth: CGFloat = 10

    var body: some View {
        Text(name)
            .font(theme.typography.text(textStyle, weight: .bold))
            .foregroundStyle(theme.palette.onSurface.color)
            .lineLimit(2)
            .padding(.leading, pointWidth + 10)
            .padding(.trailing, 12)
            .padding(.vertical, 4)
            .frame(minHeight: 26)
            .background {
                OshiLabelTagShape(pointWidth: pointWidth)
                    .fill(theme.palette.surfaceContainerHigh.color, style: FillStyle(eoFill: true))
            }
    }
}

/// 値札の形。左の端をとがらせ、とがった所の近くに丸い穴をあける（`eoFill` で塗ると穴が抜ける）。右の角は丸める。
nonisolated struct OshiLabelTagShape: Shape {
    /// とがった所の幅。
    var pointWidth: CGFloat = 10
    /// 右の角の丸み。
    var cornerRadius: CGFloat = 6
    /// 穴の半径。
    var holeRadius: CGFloat = 2.5

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = min(cornerRadius, rect.height / 2)
        path.move(to: CGPoint(x: rect.minX + pointWidth, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addArc(
            tangent1End: CGPoint(x: rect.maxX, y: rect.minY),
            tangent2End: CGPoint(x: rect.maxX, y: rect.minY + radius),
            radius: radius
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addArc(
            tangent1End: CGPoint(x: rect.maxX, y: rect.maxY),
            tangent2End: CGPoint(x: rect.maxX - radius, y: rect.maxY),
            radius: radius
        )
        path.addLine(to: CGPoint(x: rect.minX + pointWidth, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        path.addEllipse(in: CGRect(
            x: rect.minX + pointWidth - holeRadius,
            y: rect.midY - holeRadius,
            width: holeRadius * 2,
            height: holeRadius * 2
        ))
        return path
    }
}

/// 推しの編集に出す、付けたラベルの札。名前の右の × で外す（外すのは「保存」で確定する）。
struct OshiLabelChip: View {
    let name: String
    let onRemove: () -> Void

    @Environment(\.appTheme) private var theme

    var body: some View {
        HStack(spacing: 2) {
            Text(name)
                .font(theme.typography.text(.footnote, weight: .bold))
                .foregroundStyle(theme.palette.onSurface.color)
                .lineLimit(2)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(theme.palette.onSurface.color)
                    .frame(width: 24, height: 24)
                    .background(theme.palette.outlineVariant.color, in: Circle())
                    // 押せる範囲は札の高さいっぱいに広げる
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("\(name)を外す"))
            .accessibilityIdentifier("oshiEditor.removeLabel")
        }
        .padding(.leading, 12)
        .padding(.trailing, 2)
        .frame(minHeight: 34)
        .background(theme.palette.surfaceContainerHigh.color, in: Capsule())
    }
}

/// 1 位の推しの名前の横に付ける王冠の印（`最推し`）。ラベルの表示では大きいカードを出さないので、この印でいちばんの推しだと伝える。
/// 読み上げは行の読み上げに含めるので、ここでは読ませない。
struct OshiCrownBadge: View {
    @Environment(\.appTheme) private var theme

    var body: some View {
        Label {
            Text("最推し")
        } icon: {
            Image(systemName: "crown.fill")
        }
        .labelStyle(OshiCrownBadgeLabelStyle())
        .font(theme.typography.text(.caption2, weight: .bold))
        .foregroundStyle(theme.palette.onBrand.color)
        .lineLimit(1)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(theme.palette.brand.color, in: Capsule())
        .fixedSize()
        .accessibilityHidden(true)
    }
}

/// 王冠の印の並べ方。印と文字の間を詰める。
private struct OshiCrownBadgeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 2) {
            configuration.icon
            configuration.title
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        OshiLabelTag(name: "舞台")
        OshiLabelTag(name: "とても長いユニットの名前のラベル")
        OshiCrownBadge()
        FlowLayout {
            ForEach(["LUMINA", "舞台", "声優", "配信", "ユニット"], id: \.self) { name in
                OshiLabelTag(name: name)
            }
        }
    }
    .padding()
}

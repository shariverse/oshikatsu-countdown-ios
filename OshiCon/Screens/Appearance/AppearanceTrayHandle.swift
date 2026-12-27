//
//  AppearanceTrayHandle.swift
//  OshiCon
//

import SwiftUI

/// 着せ替えの画面で、見本の下に置いた設定のトレー（`AppearanceEditorTray`）の上の端のつまみ。
///
/// 引き上げるとトレーを広げ（見本を小さくする）、引き下げると戻す。引けない人のため、押しても切り替わる。
struct AppearanceTrayHandle: View {
    /// トレーを広げているか。
    let isExpanded: Bool
    /// 広げる（true）・戻す（false）とき。
    let onChange: (Bool) -> Void

    @Environment(\.appTheme) private var theme

    /// つまみの行の高さ（pt）。設定の場所を取らないよう低くし、代わりに横いっぱいを押せるようにする。
    private static let height: CGFloat = 24
    /// 広げる・戻すと決める、縦に動かした長さ（pt）。
    private static let dragThreshold: CGFloat = 24

    var body: some View {
        Button {
            onChange(!isExpanded)
        } label: {
            Capsule()
                .fill(theme.palette.onSurfaceVariant.color.opacity(0.5))
                .frame(width: 40, height: 5)
                .frame(maxWidth: .infinity, minHeight: Self.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .highPriorityGesture(Self.dragGesture(onChange: onChange))
        .accessibilityLabel(isExpanded ? Text("見本を大きくする") : Text("設定を広げる"))
        .accessibilityIdentifier("appearance.trayHandle")
    }

    /// 縦に引いて広げる・戻す動き。引いている途中で決まった長さを超えたら切り替える。
    /// トレーごと動くので、画面の座標で測る。
    static func dragGesture(onChange: @escaping (Bool) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .onChanged { value in
                let translation = value.translation
                guard abs(translation.height) > dragThreshold, abs(translation.height) > abs(translation.width) else {
                    return
                }
                onChange(translation.height < 0)
            }
    }
}

#Preview {
    @Previewable @State var isExpanded = false
    AppearanceTrayHandle(isExpanded: isExpanded) { isExpanded = $0 }
}

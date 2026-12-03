//
//  SidebarOverlayDismissal.swift
//  OshiCon
//

import SwiftUI
import UIKit

/// サイドバーを右の列に重ねて出しているとき、サイドバーでタブを選んだらサイドバーを閉じる（#339）。
///
/// iOS 17・18 の iPad の縦向きでは、`NavigationSplitView` のサイドバーは右の列に重ねて出る（`UISplitViewController` の `oneOverSecondary`）。
/// SwiftUI はサイドバーの `List` で選んでもサイドバーを閉じないので、閉じないまま右の列の行（設定の「着せ替え」など）を押すと、
/// 最初のひと押しはサイドバーを閉じるだけになり、画面が開かない。そこで、サイドバーの外を押したときと同じく、UIKit の分割ビューに隠させる。
///
/// - 並べて出しているとき（横向き・iOS 26 の 13 インチの縦向き）は何もしない
/// - `NavigationSplitView(columnVisibility:)` では閉じない。Binding を持つと、縦向きで閉じた後に横向きにしても、サイドバーが隠れたままになる
/// - 行を `NavigationLink(value:)` にする・選択を保存した状態に結ぶ・サイドバーの列で `dismiss` を呼ぶ、のどれでも iOS 18 では閉じなかった
struct SidebarOverlayDismissal: UIViewRepresentable {
    /// 選んでいるタブ。変わったらサイドバーを閉じる。
    let selection: AppTab

    final class Coordinator {
        var selection: AppTab?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        let previous = context.coordinator.selection
        context.coordinator.selection = selection
        guard let previous, previous != selection else {
            return
        }
        // 画面の更新の途中で分割ビューを動かさないよう、更新が終わってから閉じる
        Task { @MainActor [weak uiView] in
            uiView?.hideOverlaidSidebar()
        }
    }
}

private extension UIView {
    /// この View を含む分割ビューが、サイドバーを右の列に重ねて出していれば隠す。
    func hideOverlaidSidebar() {
        var responder: UIResponder? = self
        while let current = responder, !(current is UIViewController) {
            responder = current.next
        }
        // `hide(_:)` は列の形（style が unspecified でない）の分割ビューだけで使える
        guard let splitViewController = (responder as? UIViewController)?.splitViewController,
              splitViewController.style != .unspecified else {
            return
        }
        switch splitViewController.displayMode {
        case .oneOverSecondary, .twoOverSecondary:
            splitViewController.hide(.primary)
        default:
            break
        }
    }
}

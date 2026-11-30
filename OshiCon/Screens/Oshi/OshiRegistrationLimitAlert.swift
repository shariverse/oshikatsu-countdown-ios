//
//  OshiRegistrationLimitAlert.swift
//  OshiCon
//

import SwiftUI

/// 無料で登録できる推しの人数に達したときのアラート（`OshiRegistrationLimit`）。
/// 推しの一覧の「推しを登録」では、登録のシートを開かずにこれを出し、「Plus を見る」で課金画面を開く。
/// 登録のシートの中（開いた後に Plus が切れたとき）では、課金画面のシートを重ねられないので「閉じる」だけにする。
private struct OshiRegistrationLimitAlert: ViewModifier {
    @Binding var isPresented: Bool
    /// 「Plus を見る」を置くか。
    let offersPlus: Bool

    @Environment(\.openPlusPaywall) private var openPlusPaywall

    func body(content: Content) -> some View {
        content
            .alert("無料で登録できる推しは \(OshiRegistrationLimit.freeLimit) 人までです", isPresented: $isPresented) {
                if offersPlus {
                    Button("Plus を見る") {
                        openPlusPaywall()
                    }
                }
                Button("閉じる", role: .cancel) {}
            } message: {
                Text("Plus にすると、\(OshiRegistrationLimit.firstPlusOnlyPosition) 人目からも登録できます。")
            }
    }
}

extension View {
    /// 無料で登録できる推しの人数に達したときのアラートを出す。
    /// - Parameter offersPlus: 「Plus を見る」（課金画面を開く）を置くか
    func oshiRegistrationLimitAlert(isPresented: Binding<Bool>, offersPlus: Bool) -> some View {
        modifier(OshiRegistrationLimitAlert(isPresented: isPresented, offersPlus: offersPlus))
    }
}

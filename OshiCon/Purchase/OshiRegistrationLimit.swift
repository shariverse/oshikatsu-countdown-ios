//
//  OshiRegistrationLimit.swift
//  OshiCon
//

/// 推しを新しく登録できるかの規則。無料（Plus が使えない。未購入・解約・期限切れ）なら `freeLimit` 人まで、Plus なら上限は無い。
///
/// 止めるのは新しく登録するときだけ。前の版で上限より多く登録した人・Plus が切れた人の推しは消さず、表示・編集・削除・並べ替えは今までどおり。
/// 画面の文言（「無料で登録できる推しは 5 人までです」「6 人目から」など）の数も、ここから入れる。
nonisolated enum OshiRegistrationLimit {
    /// 無料で登録できる推しの人数。
    static let freeLimit = 5

    /// 何人目から Plus が要るか（文言の「6 人目から」「6 人以上」）。
    static var firstPlusOnlyPosition: Int {
        freeLimit + 1
    }

    /// 推しを新しく登録できるか。
    /// - Parameters:
    ///   - registeredCount: 今登録している推しの人数
    ///   - isPlusUnlocked: Plus が使えるか
    static func canRegister(registeredCount: Int, isPlusUnlocked: Bool) -> Bool {
        isPlusUnlocked || registeredCount < freeLimit
    }

    /// 無料で登録できる人数に達していて、推しを新しく登録できない（`OshiEditing.save`）。
    struct Reached: Error, Equatable {}
}

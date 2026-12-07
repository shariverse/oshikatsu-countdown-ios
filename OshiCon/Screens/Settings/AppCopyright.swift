//
//  AppCopyright.swift
//  OshiCon
//

import Foundation

/// このアプリの著作権表示（設定の「このアプリについて」に出す）。
///
/// 年と名義はリポジトリの `LICENSE` の 1 行目と同じにする（`AppCopyrightTests` で確かめる）。
/// App Store Connect の「著作権」の欄に入れるときも、これと同じ文字にする。
nonisolated enum AppCopyright {
    /// 著作権表示（© と最初に公開した年、名義）。どの言語でも訳さない。
    static let notice = "© 2024 Takumi Muraishi"
}

//
//  OshiLabelText.swift
//  OshiCon
//

import Foundation

/// 推しのラベルの画面に出す文言（画面から切り離してテストする）。推しの名前の並べ方・人数・削除の確認・読み上げ。
nonisolated enum OshiLabelText {
    /// 推しの名前を並べる（`ミナト・レン`）。並びは渡した順（推しの並びの順）。
    static func names(of oshis: [Oshi], locale: Locale = .app) -> String {
        let separator = String(localized: LocalizedStringResource("・", locale: locale, comment: "推しの名前を並べるときの区切り（ラベルの推し）"))
        return oshis.map(\.name).joined(separator: separator)
    }

    /// ラベルを付けた推しの人数（`2 人`）。
    static func memberCount(_ count: Int, locale: Locale = .app) -> String {
        String(localized: LocalizedStringResource("\(count) 人", locale: locale, comment: "ラベルを付けた推しの人数"))
    }

    /// ホームでラベルを選んだときに、絞り込みの下に添える文（`ミナト・レン の予定`）。
    static func eventsCaption(of oshis: [Oshi], locale: Locale = .app) -> String {
        let names = names(of: oshis, locale: locale)
        return String(localized: LocalizedStringResource("\(names) の予定", locale: locale, comment: "ホームでラベルを選んだときの、出している予定の推し"))
    }

    /// ラベルの削除の確認の本文。外れる推しがいれば名前と人数を出す。推しと予定は消えないことを伝える。
    static func deleteMessage(removingFrom oshis: [Oshi], locale: Locale = .app) -> String {
        guard !oshis.isEmpty else {
            return String(localized: LocalizedStringResource("推しと予定は削除されません。", locale: locale))
        }
        let names = names(of: oshis, locale: locale)
        let count = oshis.count
        return String(localized: LocalizedStringResource(
            "\(names) の \(count) 人から、このラベルが外れます。推しと予定は削除されません。",
            locale: locale
        ))
    }

    /// 推しの一覧のラベルの見出しの読み上げ（`舞台、ラベル、2 人`）。ラベルの無い推しの見出しは `ラベルなし、2 人`。
    static func sectionHeaderSpeech(label: OshiLabel?, memberCount count: Int, locale: Locale = .app) -> String {
        let parts = if let label {
            [label.name, String(localized: LocalizedStringResource("ラベル", locale: locale)), memberCount(count, locale: locale)]
        } else {
            [String(localized: LocalizedStringResource("ラベルなし", locale: locale)), memberCount(count, locale: locale)]
        }
        return EventText.joinedForSpeech(parts, locale: locale)
    }

    /// ホームの絞り込みのラベルの読み上げ（`ラベル 舞台`）。推しの名前と聞き分けられるようにする。
    static func filterSpeech(label: OshiLabel, locale: Locale = .app) -> String {
        let name = label.name
        return String(localized: LocalizedStringResource("ラベル \(name)", locale: locale, comment: "ホームの絞り込みのラベルの読み上げ。推しの名前と区別する"))
    }
}

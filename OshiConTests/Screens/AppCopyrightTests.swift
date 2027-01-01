//
//  AppCopyrightTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

/// 設定に出す著作権表示（`AppCopyright`）が、リポジトリの `LICENSE`・README と食い違わないこと。
struct AppCopyrightTests {
    /// リポジトリの最上位（このファイルは OshiConTests/Screens/ にある）。
    private static let repository = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    /// 説明文の catalog のキー（`SettingsScreen` の `CopyrightNotice`）。
    private static let explanationKey = "このアプリのプログラム・絵・文章は、著作権で保護されています。許可なく複製・改変・再配布することはできません。"

    @Test("表示は © と年と名義だけで、訳さない")
    func notice() {
        #expect(AppCopyright.notice == "© 2026 Takumi Muraishi")
    }

    @Test("LICENSE の 1 行目と同じ年と名義")
    func matchesLicense() throws {
        let license = try String(contentsOf: Self.repository.appending(path: "LICENSE"), encoding: .utf8)
        let firstLine = try #require(license.split(separator: "\n").first)
        let expected = AppCopyright.notice.replacingOccurrences(of: "©", with: "Copyright (c)") + ". All rights reserved."
        #expect(String(firstLine) == expected)
    }

    @Test("README の License の節と同じ表示")
    func matchesReadme() throws {
        let readme = try String(contentsOf: Self.repository.appending(path: "README.md"), encoding: .utf8)
        #expect(readme.contains("\(AppCopyright.notice). All rights reserved."))
    }

    @Test("説明文を 12 言語に訳している")
    func explanationIsTranslated() throws {
        let url = Self.repository.appending(path: "Shared/Resources/Localizable.xcstrings")
        let catalog = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: Any])
        let entry = try #require(strings[Self.explanationKey] as? [String: Any])
        let localizations = try #require(entry["localizations"] as? [String: Any])
        let languages = ["en", "ja", "zh-Hans", "zh-Hant", "ko", "fr", "de", "es", "pt-BR", "it", "th", "id"]
        #expect(Set(localizations.keys) == Set(languages))
    }

    @Test("アプリの英語の説明文を読める")
    func explanationResolvesInEnglish() {
        let resource = LocalizedStringResource(String.LocalizationValue(Self.explanationKey), locale: Locale(identifier: "en"))
        let text = String(localized: resource)
        #expect(text.hasPrefix("The code, artwork and text of this app are protected by copyright."))
    }
}

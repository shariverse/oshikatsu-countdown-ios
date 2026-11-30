//
//  OshiLabelNameTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

struct OshiLabelNameTests {
    private static let family = "👨‍👩‍👧"
    private let field = InputField.oshiLabelName

    @Test("ラベルの名前は推しの名前と同じく 20 文字までで、必須")
    func limitAndRequired() {
        #expect(field.maxLength == 20)
        #expect(field.maxLength == InputField.oshiName.maxLength)
        #expect(field.isRequired)
    }

    @Test("空と空白だけは、保存できない空の名前")
    func emptyName() {
        #expect(field.normalized("").isEmpty)
        #expect(field.normalized(" 　\n\t").isEmpty)
        #expect(!field.isValid(""))
        #expect(!field.isValid("　"))
        #expect(field.isValid(" LUMINA "))
    }

    @Test("前後の空白を落とし、続く空白を 1 つに潰す")
    func collapsesWhitespace() {
        #expect(field.normalized("　Hey!  Say!\nJUMP ") == "Hey! Say! JUMP")
    }

    @Test("上限ちょうどは切らず、超えた分を切る。見た目の 1 文字で数え、絵文字を途中で切らない")
    func limitByGraphemeCluster() {
        let atLimit = String(repeating: "あ", count: 20)
        #expect(field.normalized(atLimit) == atLimit)
        #expect(!field.exceedsLimit(atLimit))
        #expect(field.exceedsLimit(atLimit + "い"))
        #expect(field.normalized(atLimit + "い") == atLimit)

        let emojis = String(repeating: Self.family, count: 20)
        #expect(field.length(of: emojis) == 20)
        #expect(!field.exceedsLimit(emojis))
        #expect(field.normalized(emojis + "🇯🇵") == emojis)
        #expect(field.normalized(String(repeating: "a", count: 19) + Self.family + "b") == String(repeating: "a", count: 19) + Self.family)
    }

    @Test(
        "大文字・小文字と全角・半角の違いは同じ名前",
        arguments: [
            ("LUMINA", "lumina"),
            ("LUMINA", "ＬＵＭＩＮＡ"),
            ("ｷﾝﾌﾟﾘ", "キンプリ"),
            ("乃木坂46", "乃木坂４６"),
            (" LUMINA ", "LUMINA"),
            ("Hey!  Say! JUMP", "hey! say! jump")
        ]
    )
    func sameName(lhs: String, rhs: String) {
        #expect(OshiLabelName.isSameName(lhs, rhs))
        #expect(OshiLabelName.isSameName(rhs, lhs))
    }

    @Test(
        "ひらがなとカタカナ・濁点・空白の有無が違う名前は別の名前。上限より後ろだけが違う名前は同じ名前",
        arguments: [
            ("さくら", "サクラ", false),
            ("ハート", "ハード", false),
            ("Hey!Say!JUMP", "Hey! Say! JUMP", false),
            // 保存する名前は上限で切るので、上限より後ろだけが違う名前は同じ名前
            (String(repeating: "あ", count: 20) + "い", String(repeating: "あ", count: 20) + "う", true)
        ]
    )
    func distinctNames(lhs: String, rhs: String, isSame: Bool) {
        #expect(OshiLabelName.isSameName(lhs, rhs) == isSame)
    }

    @Test("同じ名前のラベルを探す。名前を変えるときは自分を除く")
    func findsLabelWithSameName() {
        let lumina = OshiLabel(name: "LUMINA")
        let stella = OshiLabel(name: "STELLA")
        let labels = [lumina, stella]

        #expect(OshiLabelName.label(named: "lumina", in: labels) == lumina)
        #expect(OshiLabelName.label(named: " ＳＴＥＬＬＡ ", in: labels) == stella)
        #expect(OshiLabelName.label(named: "NOVA", in: labels) == nil)
        #expect(OshiLabelName.label(named: "lumina", in: labels, excluding: lumina.id) == nil)
        #expect(OshiLabelName.label(named: "stella", in: labels, excluding: lumina.id) == stella)
        #expect(OshiLabelName.label(named: "LUMINA", in: []) == nil)
    }
}

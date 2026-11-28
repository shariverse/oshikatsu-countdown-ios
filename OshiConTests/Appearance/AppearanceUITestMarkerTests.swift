//
//  AppearanceUITestMarkerTests.swift
//  OshiConTests
//

@testable import OshiCon
import Testing

struct AppearanceUITestMarkerTests {
    private let photo = "00000000-0000-0000-0000-000000000001.jpg"

    @Test("標準の見た目は standard")
    func standard() {
        #expect(AppearanceUITestMarker.value(of: .standard) == "standard")
    }

    @Test("Plus でなければ、写真と飾りを選んでいても standard")
    func lockedIsStandard() {
        let settings = AppearanceSettings(isDecorationEnabled: true, backgroundPhotoFileName: photo)
        #expect(AppearanceUITestMarker.value(of: AppearanceRendering(settings: settings, isPlusUnlocked: false)) == "standard")
    }

    @Test("背景の写真は暗幕とぼかしによらず photo、飾りは decoration で表す", arguments: [
        (AppearanceBackgroundStyle(scrim: 0, blur: 0), false, "photo"),
        (.default, true, "photo,decoration"),
        (AppearanceBackgroundStyle(scrim: 1, blur: 1), false, "photo")
    ])
    func photoAndDecoration(style: AppearanceBackgroundStyle, decoration: Bool, expected: String) {
        let rendering = AppearanceRendering(
            backgroundPhoto: .init(fileName: photo, style: style),
            decoration: decoration ? .default : nil
        )
        #expect(AppearanceUITestMarker.value(of: rendering) == expected)
    }

    @Test("飾りだけは decoration")
    func decorationOnly() {
        let rendering = AppearanceRendering(backgroundPhoto: nil, decoration: .default)
        #expect(AppearanceUITestMarker.value(of: rendering) == "decoration")
    }

    @Test("ホームはカードの見た目（cardGlass・cardPhoto）と一覧のカードを透かすか（listGlass）も表す。推し色は表さない", arguments: [
        (AppearanceCardLook.oshiColor, false, "standard"),
        (.glass, false, "cardGlass"),
        (.oshiPhoto, false, "cardPhoto"),
        (.oshiColor, true, "listGlass"),
        (.glass, true, "cardGlass,listGlass")
    ])
    func card(look: AppearanceCardLook, isListTranslucent: Bool, expected: String) {
        let card = AppearanceCardStyle(look: look, isListTranslucent: isListTranslucent)
        let rendering = AppearanceRendering(backgroundPhoto: nil, decoration: nil, card: card)
        #expect(AppearanceUITestMarker.value(of: rendering, includesCard: true) == expected)
        // カードの見た目が効かない画面（予定の詳細）では表さない
        #expect(AppearanceUITestMarker.value(of: rendering) == "standard")
    }

    @Test("カードの見た目は、背景の写真と飾りの後ろにつなぐ")
    func cardAfterGround() {
        let rendering = AppearanceRendering(
            backgroundPhoto: .init(fileName: photo, style: .default),
            decoration: .default,
            card: AppearanceCardStyle(look: .oshiPhoto, isListTranslucent: true)
        )
        #expect(AppearanceUITestMarker.value(of: rendering, includesCard: true) == "photo,decoration,cardPhoto,listGlass")
        #expect(AppearanceUITestMarker.value(of: rendering) == "photo,decoration")
    }
}

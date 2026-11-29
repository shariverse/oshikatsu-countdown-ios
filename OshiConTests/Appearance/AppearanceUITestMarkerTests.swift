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

    @Test("背景の写真は暗幕とぼかしによらず photo、飾りは形と並べ方を添えた decoration で表す", arguments: [
        (AppearanceBackgroundStyle(scrim: 0, blur: 0), false, "photo"),
        (.default, true, "photo,decoration:circle:grid"),
        (AppearanceBackgroundStyle(scrim: 1, blur: 1), false, "photo")
    ])
    func photoAndDecoration(style: AppearanceBackgroundStyle, decoration: Bool, expected: String) {
        let rendering = AppearanceRendering(
            backgroundPhoto: .init(fileName: photo, style: style),
            decoration: decoration ? .default : nil
        )
        #expect(AppearanceUITestMarker.value(of: rendering) == expected)
    }

    @Test("飾りだけは decoration（形と並べ方を添える）")
    func decorationOnly() {
        let rendering = AppearanceRendering(backgroundPhoto: nil, decoration: .default)
        #expect(AppearanceUITestMarker.value(of: rendering) == "decoration:circle:grid")
    }

    @Test("飾りの形と並べ方は生の値で表す", arguments: OshiPhotoDecorationShape.allCases)
    func decorationShapeAndArrangement(shape: OshiPhotoDecorationShape) {
        for arrangement in OshiPhotoDecorationArrangement.allCases {
            let rendering = AppearanceRendering(
                backgroundPhoto: .init(fileName: photo, style: .default),
                decoration: OshiPhotoDecorationStyle(shape: shape, arrangement: arrangement)
            )
            #expect(AppearanceUITestMarker.value(of: rendering) == "photo,decoration:\(shape.rawValue):\(arrangement.rawValue)")
        }
        let hearts = AppearanceRendering(backgroundPhoto: nil, decoration: OshiPhotoDecorationStyle(shape: .heart, arrangement: .scatter))
        #expect(AppearanceUITestMarker.value(of: hearts) == "decoration:heart:scatter")
    }
}

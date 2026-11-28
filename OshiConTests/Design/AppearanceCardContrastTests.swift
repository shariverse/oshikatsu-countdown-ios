//
//  AppearanceCardContrastTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

/// 着せ替えのカード（ガラス・推しの写真・透かした一覧のカード）の上の文字が、後ろの色・透け具合・推し色・外観によらず 4.5:1 以上になるか。
/// `PaletteContrastTests` と同じく、出荷するテーマと 12 色で染めたテーマ、ライトとダークで確かめる。
struct AppearanceCardContrastTests {
    /// 確かめる透け具合（0〜1 を 5% 刻み。スライダーは 5% 刻みで動く）。
    nonisolated static let transparencies = stride(from: 0.0, through: 1.0, by: 0.05).map { ($0 * 100).rounded() / 100 }

    /// 後ろに来うる色の例。白・黒のほか、灰色・原色・テーマの地（標準の地でガラスを選んだとき）。
    nonisolated static let sampleBackdrops: [RGBColor] = [
        .white, .black, RGBColor(hex: 0x808080), RGBColor(hex: 0xFF0000), RGBColor(hex: 0x00FF00), RGBColor(hex: 0x0000FF),
        RGBColor(hex: 0xFFFF00), RGBColor(hex: 0x00FFFF), RGBColor(hex: 0xFF00FF)
    ]

    // MARK: - ガラス

    @Test("ガラスのカードの白い文字は、後ろが白でも黒でも、どの透け具合でも 4.5:1 以上", arguments: OshiColor.allCases)
    func glassText(color: OshiColor) {
        for transparency in Self.transparencies {
            let grounds = AppearanceCardContrast.glassGrounds(color: color, transparency: transparency)
            #expect(AppearanceCardContrast.passes(text: .white, on: grounds), "\(color) \(transparency)")
            for ground in grounds {
                #expect(RGBColor.white.contrastRatio(with: ground) >= 4.5, "\(color) \(transparency)")
            }
        }
    }

    @Test("ガラスのカードの白い文字は、間の色（灰色・原色・テーマの地）の後ろでも 4.5:1 以上", arguments: OshiColor.allCases)
    func glassTextOnSampleBackdrops(color: OshiColor) {
        let themeGrounds = PaletteContrastTests.themes.flatMap { theme in
            theme.decoration.screenBackground.textGrounds(background: theme.palette.background).flatMap { [$0.light, $0.dark] }
        }
        for transparency in Self.transparencies {
            let fill = AppearanceCardContrast.glassFillOpacity(transparency: transparency)
            let shade = AppearanceCardContrast.glassShadeOpacity(color: color, transparency: transparency)
            for backdrop in Self.sampleBackdrops + themeGrounds {
                let ground = backdrop.mixed(with: color.rgb, fraction: fill).mixed(with: .black, fraction: shade)
                #expect(RGBColor.white.contrastRatio(with: ground) >= 4.5, "\(color) \(transparency) \(backdrop)")
            }
        }
    }

    @Test("ガラスのカードの札（黒を重ねた地）の白い文字も 4.5:1 以上", arguments: OshiColor.allCases)
    func glassTag(color: OshiColor) {
        for transparency in Self.transparencies {
            let plates = AppearanceCardContrast.glassGrounds(color: color, transparency: transparency).map {
                $0.mixed(with: .black, fraction: AppearanceCardContrast.darkTagPlateOpacity)
            }
            #expect(AppearanceCardContrast.passes(text: .white, on: plates), "\(color) \(transparency)")
        }
    }

    @Test("透けない（0%）なら推し色の塗りのままで、黒を重ねない。いちばん透けても推し色の塗りを 20% 残す", arguments: OshiColor.allCases)
    func glassEnds(color: OshiColor) {
        #expect(AppearanceCardContrast.glassFillOpacity(transparency: 0) == 1)
        #expect(AppearanceCardContrast.glassShadeOpacity(color: color, transparency: 0) == 0)
        #expect(abs(AppearanceCardContrast.glassFillOpacity(transparency: 1) - 0.2) < 0.000_001)
        #expect(AppearanceCardContrast.glassShadeOpacity(color: color, transparency: 1) < 1)
    }

    @Test("ガラスの黒は、白い文字に要るいちばん薄い濃さ（0.01 薄くすると 4.5:1 に届かない）", arguments: OshiColor.allCases)
    func glassShadeIsMinimal(color: OshiColor) {
        for transparency in Self.transparencies {
            let shade = AppearanceCardContrast.glassShadeOpacity(color: color, transparency: transparency)
            guard shade > 0 else {
                continue
            }
            let lighter = AppearanceCardContrast.glassGrounds(color: color, transparency: transparency, shade: shade - 0.01)
            #expect(!AppearanceCardContrast.passes(text: .white, on: lighter), "\(color) \(transparency)")
        }
    }

    @Test("透けるほど後ろが見える（推し色の塗りと黒を合わせた不透明度が減る）", arguments: OshiColor.allCases)
    func glassShowsMoreWhenMoreTransparent(color: OshiColor) {
        let visible = Self.transparencies.map { transparency in
            let fill = AppearanceCardContrast.glassFillOpacity(transparency: transparency)
            let shade = AppearanceCardContrast.glassShadeOpacity(color: color, transparency: transparency)
            return (1 - fill) * (1 - shade)
        }
        #expect(visible.first == 0)
        for (previous, next) in zip(visible, visible.dropFirst()) {
            #expect(next >= previous - 0.000_001, "\(color)")
        }
        #expect((visible.last ?? 0) > 0.3, "\(color)")
    }

    @Test("透け具合の範囲の外と数でない値は、範囲に収めて塗りの不透明度を決める")
    func fillOpacityClamps() {
        #expect(AppearanceCardContrast.fillOpacity(transparency: -1) == 1)
        #expect(abs(AppearanceCardContrast.fillOpacity(transparency: 2) - 0.2) < 0.000_001)
        #expect(
            AppearanceCardContrast.fillOpacity(transparency: .nan)
                == AppearanceCardContrast.fillOpacity(transparency: AppearanceCardStyle.defaultTransparency)
        )
    }

    // MARK: - 推しの写真

    @Test("推しの写真の地の白い文字は、写真が白でも黒でも、グラデーションのどこでも 4.5:1 以上")
    func photoText() {
        for stop in AppearanceCardContrast.photoShadeStops {
            let grounds = AppearanceCardContrast.photoGrounds(shade: stop)
            #expect(AppearanceCardContrast.passes(text: .white, on: grounds), "\(stop)")
            let plates = grounds.map { $0.mixed(with: .black, fraction: AppearanceCardContrast.darkTagPlateOpacity) }
            #expect(AppearanceCardContrast.passes(text: .white, on: plates), "\(stop)")
        }
        for backdrop in Self.sampleBackdrops {
            let ground = backdrop.mixed(with: AppearanceCardContrast.photoShadeColor, fraction: AppearanceCardContrast.photoShadeMinimum)
            #expect(RGBColor.white.contrastRatio(with: ground) >= 4.5, "\(backdrop)")
        }
    }

    @Test("推しの写真のグラデーションは、デザインの濃さより薄くせず、下ほど濃い形を保つ。下限はいちばん薄い濃さ")
    func photoStops() {
        let stops = AppearanceCardContrast.photoShadeStops
        let minimum = AppearanceCardContrast.photoShadeMinimum
        #expect(stops.count == AppearanceCardContrast.photoShadeDesignStops.count)
        for (stop, design) in zip(stops, AppearanceCardContrast.photoShadeDesignStops) {
            #expect(stop >= design)
            #expect(stop >= minimum)
        }
        #expect(stops.last == stops.max())
        #expect(!AppearanceCardContrast.passes(text: .white, on: AppearanceCardContrast.photoGrounds(shade: minimum - 0.01)))
    }

    // MARK: - 一覧のカード

    @Test(
        "透かした一覧のカードの本文と補助テキストは、後ろが白でも黒でも、どの透け具合でも 4.5:1 以上（ライトとダーク）",
        arguments: PaletteContrastTests.themes, [false, true]
    )
    func listText(theme: AppTheme, isDark: Bool) {
        let texts = AppearanceCardContrast.listTextColors(in: theme, isDark: isDark)
        for transparency in Self.transparencies {
            let opacity = AppearanceCardContrast.listSurfaceOpacity(transparency: transparency, in: theme, isDark: isDark)
            let grounds = AppearanceCardContrast.listGrounds(surfaceOpacity: opacity, in: theme, isDark: isDark)
            for text in texts {
                #expect(AppearanceCardContrast.passes(text: text, on: grounds), "\(transparency)")
            }
            let surface = theme.palette.surface.resolved(isDark: isDark)
            for backdrop in Self.sampleBackdrops {
                let ground = backdrop.mixed(with: surface, fraction: opacity)
                for text in texts {
                    #expect(text.contrastRatio(with: ground) >= 4.5, "\(transparency) \(backdrop)")
                }
            }
        }
    }

    @Test("一覧のカードの地は、透け具合の不透明度より薄くせず、文字の下限を下回らない。透けない（0%）なら不透明", arguments: PaletteContrastTests.themes, [false, true])
    func listOpacity(theme: AppTheme, isDark: Bool) {
        let minimum = AppearanceCardContrast.minimumListSurfaceOpacity(in: theme, isDark: isDark)
        #expect(minimum < 1)
        #expect(AppearanceCardContrast.listSurfaceOpacity(transparency: 0, in: theme, isDark: isDark) == 1)
        for transparency in Self.transparencies {
            let opacity = AppearanceCardContrast.listSurfaceOpacity(transparency: transparency, in: theme, isDark: isDark)
            #expect(opacity >= AppearanceCardContrast.fillOpacity(transparency: transparency))
            #expect(opacity >= minimum)
        }
        // 下限は、本文と補助テキストに要るいちばん薄い濃さ
        let lighter = AppearanceCardContrast.listGrounds(surfaceOpacity: minimum - 0.01, in: theme, isDark: isDark)
        let texts = AppearanceCardContrast.listTextColors(in: theme, isDark: isDark)
        #expect(!texts.allSatisfy { AppearanceCardContrast.passes(text: $0, on: lighter) })
    }

    @Test("透かした一覧のカードの推し色の残り日数は、カードの地の色の札の上で 4.5:1 以上（ライトとダーク）", arguments: PaletteContrastTests.themes, [false, true])
    func listDaysOnPlate(theme: AppTheme, isDark: Bool) {
        let plate = theme.palette.surface.resolved(isDark: isDark)
        for color in OshiColor.allCases {
            #expect(color.text(in: theme).resolved(isDark: isDark).contrastRatio(with: plate) >= 4.5, "\(color)")
        }
    }

    // MARK: - 判定

    @Test("地が文字より明るいところと暗いところにまたがるときは、間で文字と同じ明るさを通るので通さない")
    func passesRequiresOneSide() {
        let gray = RGBColor(hex: 0x777777)
        #expect(!AppearanceCardContrast.passes(text: gray, on: [.white, .black]))
        #expect(AppearanceCardContrast.passes(text: .white, on: [.black, RGBColor(hex: 0x333333)]))
        #expect(AppearanceCardContrast.passes(text: .black, on: [.white, RGBColor(hex: 0xEEEEEE)]))
        #expect(!AppearanceCardContrast.passes(text: .white, on: [.black, RGBColor(hex: 0xAAAAAA)]))
    }
}

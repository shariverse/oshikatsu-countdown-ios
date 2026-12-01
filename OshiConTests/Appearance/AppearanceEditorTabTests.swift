//
//  AppearanceEditorTabTests.swift
//  OshiConTests
//

import CoreGraphics
import Foundation
@testable import OshiCon
import Testing

/// 着せ替えの画面のタブごとの決まり（`AppearanceEditorTab`）と、見本の所（`AppearancePreviewRegion`）、推しの帯の点（`AppearanceSettings.hasOwnAppearance(for:)`）。
struct AppearanceEditorTabTests {
    nonisolated private static let minatoID = UUID()
    nonisolated private static let luminaID = UUID()
    nonisolated private static let common = "00000000-0000-0000-0000-0000000000C0.jpg"
    nonisolated private static let minato = "00000000-0000-0000-0000-0000000000A1.jpg"

    @Test("タブは「背景・飾り・カード・アイコン」の順に並ぶ（ステッカーは背景の次に足す）")
    func order() {
        #expect(AppearanceEditorTab.allCases == [.background, .decoration, .card, .icon])
    }

    @Test("背景は推しの帯で選んだ推しの分、飾り・カード・アイコンは全員共通")
    func scope() {
        #expect(AppearanceEditorTab.background.scope == .perOshi)
        for tab in [AppearanceEditorTab.decoration, .card, .icon] {
            #expect(tab.scope == .shared)
        }
    }

    @Test("効く画面: 背景はホーム・予定の詳細・シェア、飾りはシェアに効かない、カードはホームだけ、アイコンはホーム画面")
    func effects() {
        #expect(AppearanceEditorTab.background.effects == [.init(.home), .init(.eventDetail), .init(.share)])
        #expect(AppearanceEditorTab.decoration.effects == [.init(.home), .init(.eventDetail), .init(.share, isApplied: false)])
        #expect(AppearanceEditorTab.card.effects == [.init(.home), .init(.eventDetail, isApplied: false), .init(.share, isApplied: false)])
        #expect(AppearanceEditorTab.icon.effects == [.init(.homeScreen)])
    }

    @Test("タブの設定が映らない見本にだけ案内を出す（飾り × シェア、カード × 予定の詳細・シェア）")
    func notices() {
        #expect(AppearanceEditorTab.decoration.notice(for: .share) == .decorationOnShare)
        #expect(AppearanceEditorTab.card.notice(for: .eventDetail) == .cardOnEventDetail)
        #expect(AppearanceEditorTab.card.notice(for: .share) == .cardOnShare)
        for kind in AppearancePreview.Kind.allCases {
            #expect(AppearanceEditorTab.background.notice(for: kind) == nil)
            #expect(AppearanceEditorTab.icon.notice(for: kind) == nil)
        }
        #expect(AppearanceEditorTab.decoration.notice(for: .home) == nil)
        #expect(AppearanceEditorTab.decoration.notice(for: .eventDetail) == nil)
        #expect(AppearanceEditorTab.card.notice(for: .home) == nil)
    }

    @Test("映る見本の画面は、効く画面の札と食い違わない", arguments: AppearanceEditorTab.allCases)
    func noticesMatchEffects(tab: AppearanceEditorTab) {
        guard tab != .icon else {
            return
        }
        let screens: [AppearancePreview.Kind: AppearanceEditorScreen] = [.home: .home, .eventDetail: .eventDetail, .share: .share]
        for kind in AppearancePreview.Kind.allCases {
            let effect = tab.effects.first { $0.screen == screens[kind] }
            #expect(effect?.isApplied == (tab.notice(for: kind) == nil), "\(tab) × \(kind)")
        }
    }

    @Test("見本の中で点線で囲む所: 背景と飾りは地、カードは先頭のカード、アイコンは無し")
    func highlightedRegion() {
        #expect(AppearanceEditorTab.background.highlightedRegion == .ground)
        #expect(AppearanceEditorTab.decoration.highlightedRegion == .ground)
        #expect(AppearanceEditorTab.card.highlightedRegion == .featuredCard)
        #expect(AppearanceEditorTab.icon.highlightedRegion == nil)
    }

    @Test("見本を押した所: 先頭のカードの中ならカード、それ以外（カードが無いときも）は地。開くタブはカードと背景")
    func regionAtPoint() {
        let card = CGRect(x: 20, y: 60, width: 120, height: 80)
        #expect(AppearancePreviewRegion.region(at: CGPoint(x: 80, y: 100), featuredCard: card) == .featuredCard)
        #expect(AppearancePreviewRegion.region(at: CGPoint(x: 80, y: 200), featuredCard: card) == .ground)
        #expect(AppearancePreviewRegion.region(at: CGPoint(x: 80, y: 100), featuredCard: nil) == .ground)
        #expect(AppearancePreviewRegion.featuredCard.editorTab == .card)
        #expect(AppearancePreviewRegion.ground.editorTab == .background)
    }

    @Test("背景のタブの点: 背景が ON で、選んだ推しの画面に敷く写真（無ければ共通の写真）があるとき")
    func backgroundInUse() {
        let commonOnly = AppearanceSettings(backgroundPhotoFileName: Self.common)
        #expect(AppearanceEditorTab.background.isInUse(settings: commonOnly, oshiID: nil))
        // 推しの写真が無くても、共通の写真を敷くので点を付ける
        #expect(AppearanceEditorTab.background.isInUse(settings: commonOnly, oshiID: Self.minatoID))
        let oshiOnly = AppearanceSettings(oshiBackgroundPhotoFileNames: [Self.minatoID: Self.minato])
        #expect(AppearanceEditorTab.background.isInUse(settings: oshiOnly, oshiID: Self.minatoID))
        #expect(!AppearanceEditorTab.background.isInUse(settings: oshiOnly, oshiID: Self.luminaID))
        #expect(!AppearanceEditorTab.background.isInUse(settings: oshiOnly, oshiID: nil))
        let off = AppearanceSettings(isBackgroundEnabled: false, backgroundPhotoFileName: Self.common)
        #expect(!AppearanceEditorTab.background.isInUse(settings: off, oshiID: nil))
    }

    @Test("飾り・カード・アイコンのタブの点: 飾りが ON、カードを推し色から変えたか一覧を透かした、アイコンをピンクから変えた")
    func sharedTabsInUse() {
        let standard = AppearanceSettings()
        for tab in [AppearanceEditorTab.decoration, .card, .icon] {
            #expect(!tab.isInUse(settings: standard, oshiID: nil))
        }
        #expect(AppearanceEditorTab.decoration.isInUse(settings: AppearanceSettings(isDecorationEnabled: true), oshiID: Self.minatoID))
        #expect(AppearanceEditorTab.card.isInUse(settings: AppearanceSettings(cardStyle: AppearanceCardStyle(look: .glass)), oshiID: nil))
        let translucentList = AppearanceSettings(cardStyle: AppearanceCardStyle(isListTranslucent: true))
        #expect(AppearanceEditorTab.card.isInUse(settings: translucentList, oshiID: nil))
        // 透け具合だけを変えても、見た目は推し色のままなので点を付けない
        let transparencyOnly = AppearanceSettings(cardStyle: AppearanceCardStyle(transparency: 0.9))
        #expect(!AppearanceEditorTab.card.isInUse(settings: transparencyOnly, oshiID: nil))
        #expect(AppearanceEditorTab.icon.isInUse(settings: AppearanceSettings(appIconColor: .mint), oshiID: nil))
    }

    @Test("推しの帯の点: 「すべて」は共通の写真、推しはその推しの写真があるとき（共通の写真には戻らない）")
    func ownAppearanceMark() {
        let settings = AppearanceSettings(backgroundPhotoFileName: Self.common, oshiBackgroundPhotoFileNames: [Self.minatoID: Self.minato])
        #expect(settings.hasOwnAppearance(for: nil))
        #expect(settings.hasOwnAppearance(for: Self.minatoID))
        #expect(!settings.hasOwnAppearance(for: Self.luminaID))
        #expect(!AppearanceSettings().hasOwnAppearance(for: nil))
        // 背景を OFF にしても、選んだ写真は残っているので点を付ける
        #expect(AppearanceSettings(isBackgroundEnabled: false, backgroundPhotoFileName: Self.common).hasOwnAppearance(for: nil))
    }
}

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

    @Test("タブは「背景・ステッカー・飾り・カード・アイコン」の順に並ぶ")
    func order() {
        #expect(AppearanceEditorTab.allCases == [.background, .sticker, .decoration, .card, .icon])
    }

    @Test("背景とステッカーは推しの帯で選んだ推しの分、飾り・カード・アイコンは全員共通")
    func scope() {
        #expect(AppearanceEditorTab.background.scope == .perOshi)
        #expect(AppearanceEditorTab.sticker.scope == .perOshi)
        for tab in [AppearanceEditorTab.decoration, .card, .icon] {
            #expect(tab.scope == .shared)
        }
    }

    @Test("効く画面: 背景はホーム・予定の詳細・シェア、ステッカーと飾りはシェアに効かない、カードはホームだけ、アイコンはホーム画面")
    func effects() {
        #expect(AppearanceEditorTab.background.effects == [.init(.home), .init(.eventDetail), .init(.share)])
        #expect(AppearanceEditorTab.sticker.effects == [.init(.home), .init(.eventDetail), .init(.share, isApplied: false)])
        #expect(AppearanceEditorTab.decoration.effects == [.init(.home), .init(.eventDetail), .init(.share, isApplied: false)])
        #expect(AppearanceEditorTab.card.effects == [.init(.home), .init(.eventDetail, isApplied: false), .init(.share, isApplied: false)])
        #expect(AppearanceEditorTab.icon.effects == [.init(.homeScreen)])
    }

    @Test("タブの設定が映らない見本にだけ案内を出す（ステッカー・飾り × シェア、カード × 予定の詳細・シェア）")
    func notices() {
        #expect(AppearanceEditorTab.sticker.notice(for: .share) == .stickerOnShare)
        #expect(AppearanceEditorTab.sticker.notice(for: .home) == nil)
        #expect(AppearanceEditorTab.sticker.notice(for: .eventDetail) == nil)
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

    @Test("見本の中で点線で囲む所: 背景と飾りは地、ステッカーは置いたステッカー、カードは先頭のカード、アイコンは無し")
    func highlightedRegion() {
        #expect(AppearanceEditorTab.background.highlightedRegion == .ground)
        #expect(AppearanceEditorTab.sticker.highlightedRegion == .stickers)
        #expect(AppearanceEditorTab.decoration.highlightedRegion == .ground)
        #expect(AppearanceEditorTab.card.highlightedRegion == .featuredCard)
        #expect(AppearanceEditorTab.icon.highlightedRegion == nil)
    }

    @Test("見本を押した所: 先頭のカードの中ならカード、置いたステッカーの中ならステッカー、それ以外は地。カードはステッカーより手前")
    func regionAtPoint() {
        let card = CGRect(x: 20, y: 60, width: 120, height: 80)
        let stickers = CGRect(x: 100, y: 120, width: 60, height: 120)
        #expect(AppearancePreviewRegion.region(at: CGPoint(x: 80, y: 100), featuredCard: card) == .featuredCard)
        #expect(AppearancePreviewRegion.region(at: CGPoint(x: 80, y: 200), featuredCard: card) == .ground)
        #expect(AppearancePreviewRegion.region(at: CGPoint(x: 80, y: 100), featuredCard: nil) == .ground)
        #expect(AppearancePreviewRegion.region(at: CGPoint(x: 120, y: 130), featuredCard: card, stickers: stickers) == .featuredCard)
        #expect(AppearancePreviewRegion.region(at: CGPoint(x: 120, y: 200), featuredCard: card, stickers: stickers) == .stickers)
        #expect(AppearancePreviewRegion.region(at: CGPoint(x: 40, y: 200), featuredCard: card, stickers: stickers) == .ground)
        #expect(AppearancePreviewRegion.featuredCard.editorTab == .card)
        #expect(AppearancePreviewRegion.ground.editorTab == .background)
        #expect(AppearancePreviewRegion.stickers.editorTab == .sticker)
    }

    @Test("ステッカーのタブの点: 選んだ推しの画面（ホームか予定の詳細）に置くステッカーがあるとき（推しの置き方が無ければ共通の置き方）")
    func stickerInUse() {
        let sticker = ShelfSticker(fileName: StickerPlacementFixtures.bear)
        var settings = AppearanceSettings(stickerShelf: [sticker])
        #expect(!AppearanceEditorTab.sticker.isInUse(settings: settings, oshiID: nil))
        settings.setStickerPlacements(
            [PlacedSticker(sticker: sticker, centerX: 0.5, centerY: 0.8)],
            for: StickerPlacementTarget(screen: .eventDetail, scope: .oshi(Self.minatoID))
        )
        #expect(AppearanceEditorTab.sticker.isInUse(settings: settings, oshiID: Self.minatoID))
        #expect(!AppearanceEditorTab.sticker.isInUse(settings: settings, oshiID: Self.luminaID))
        #expect(!AppearanceEditorTab.sticker.isInUse(settings: settings, oshiID: nil))
        let homeCommon = StickerPlacementTarget(screen: .home, scope: .common)
        settings.setStickerPlacements([PlacedSticker(sticker: sticker, centerX: 0.5, centerY: 0.5)], for: homeCommon)
        // 推しの置き方が無くても、共通の置き方を使うので点を付ける
        #expect(AppearanceEditorTab.sticker.isInUse(settings: settings, oshiID: Self.luminaID))
        #expect(AppearanceEditorTab.sticker.isInUse(settings: settings, oshiID: nil))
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

    @Test("推しの帯の点: その推しのステッカーの置き方（ホームか予定の詳細）があるときも付ける（共通の置き方には戻らない）")
    func ownStickerMark() {
        let sticker = ShelfSticker(fileName: StickerPlacementFixtures.bear)
        var settings = AppearanceSettings(stickerShelf: [sticker])
        settings.setStickerPlacements(
            [PlacedSticker(sticker: sticker, centerX: 0.5, centerY: 0.8)],
            for: StickerPlacementTarget(screen: .eventDetail, scope: .oshi(Self.minatoID))
        )
        #expect(settings.hasOwnAppearance(for: Self.minatoID))
        #expect(!settings.hasOwnAppearance(for: Self.luminaID))
        #expect(!settings.hasOwnAppearance(for: nil))
        let homeCommon = StickerPlacementTarget(screen: .home, scope: .common)
        settings.setStickerPlacements([PlacedSticker(sticker: sticker, centerX: 0.5, centerY: 0.5)], for: homeCommon)
        #expect(settings.hasOwnAppearance(for: nil))
        #expect(!settings.hasOwnAppearance(for: Self.luminaID))
    }
}

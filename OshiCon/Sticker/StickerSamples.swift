//
//  StickerSamples.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// UI テストとスクリーンショットで棚に入れる見本のステッカー（`-sampleStickers`。メモリ上のストアのときだけ）。
///
/// 写真の代わりに、色分けした画像（`PhotoCropPreviewImage`）から、偽物の被写体（`FixedStickerSubjectDetector` の 2 つの楕円）を切り抜いて作る。
nonisolated enum StickerSamples {
    /// 見本のステッカーの PNG（左の大きい楕円・右の小さい楕円・両方）。作れなければ空。
    static func pngData() -> [Data] {
        let image = PhotoCropPreviewImage.make(width: 1_200, height: 900)
        guard let subjects = FixedStickerSubjectDetector.subjects(width: image.width, height: image.height) else {
            return []
        }
        let selections: [StickerSubjectSelection] = [.all, .subjects([1]), .subjects([0])]
        return selections.compactMap { selection in
            StickerRenderer.render(image: image, mask: subjects.mask(for: selection), options: .shelf)
                .flatMap(StickerRenderer.pngData(from:))
        }
    }

    /// 見本のステッカーを棚に入れる。`places` なら、ホームと予定の詳細の共通の置き方にも置く。
    @MainActor
    static func add(to store: AppearanceStore, places: Bool) async {
        var added: [ShelfSticker] = []
        for data in await Task.detached(operation: { pngData() }).value {
            if let sticker = try? await store.addSticker(pngData: data, hasOutline: true, hasShadow: true) {
                added.append(sticker)
            }
        }
        guard places else {
            return
        }
        let positions = [
            PlacedSticker(fileName: "", centerX: 0.22, centerY: 0.62, size: 0.38, rotation: -8),
            PlacedSticker(fileName: "", centerX: 0.8, centerY: 0.45, size: 0.3, rotation: 12),
            PlacedSticker(fileName: "", centerX: 0.7, centerY: 0.88, size: 0.32, rotation: 6)
        ]
        for screen in StickerScreen.allCases {
            let placed = zip(added, positions).map { sticker, position in
                PlacedSticker(
                    fileName: sticker.fileName,
                    centerX: position.centerX,
                    // 予定の詳細は、中身のカードの下に見えるよう下のほうに置く
                    centerY: screen == .eventDetail ? max(position.centerY, 0.8) : position.centerY,
                    size: position.size,
                    rotation: position.rotation
                )
            }
            store.setStickerPlacements(placed, for: StickerPlacementTarget(screen: screen, scope: .common))
        }
    }
}

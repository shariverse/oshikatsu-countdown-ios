//
//  OshiPhotoDecorationView.swift
//  OshiCon
//

import SwiftUI

/// 着せ替えの飾り（Plus）。選んだ推しの写真を、選んだ形（`OshiPhotoDecorationShape`）にして並べ方のとおりに置く
/// （`OshiPhotoDecoration`・`OshiPhotoDecorationLayout`）。地は描かない（透明）。
///
/// ホームと予定の詳細の地の色、または背景の写真（`AppearanceBackgroundPhotoView`）の上に重ねる。
/// 写真は `photos`（推しの写真の置き場所）から、いちばん大きい枠の大きさに縮め、形の画像（`OshiPhotoDecorationSprite`）にしてメインの外で読む。読む前はテーマの模様を描く。
/// ほかの画面（課金画面・シェアのカード・テーマの見本）の地（`ThemeScreenBackground`）は変えない。
struct OshiPhotoDecorationLayer: View {
    let oshis: [Oshi]
    let style: OshiPhotoDecorationStyle
    var photos = OshiPhotoLibrary.shared

    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appTheme) private var theme
    @State private var sprites = OshiPhotoDecorationSprites.empty

    nonisolated private struct LoadRequest: Equatable, Sendable {
        let photos: [OshiPhotoDecorationSprites.Source]
        let shape: OshiPhotoDecorationShape
        let decodePixelLength: Int
        let spritePixelLength: Int
    }

    var body: some View {
        let decoration = OshiPhotoDecoration(oshis: oshis, style: style)
        let isDark = colorScheme == .dark
        let request = LoadRequest(
            photos: decoration.photos.map { photo in
                OshiPhotoDecorationSprites.Source(
                    fileName: photo.fileName,
                    // 推し色を使わない形は、外観が変わっても読み直さない
                    tint: OshiPhotoDecorationSprite.usesTint(decoration.shape)
                        ? OshiPhotoDecorationSprite.Tint(ring: photo.color.text(in: theme).resolved(isDark: isDark), heart: photo.color.rgb)
                        : .unused
                )
            },
            shape: decoration.shape,
            decodePixelLength: OshiPhotoDecoration.decodePixelLength(displayScale: displayScale),
            spritePixelLength: OshiPhotoDecorationSprite.pixelLength(of: decoration.shape, displayScale: displayScale)
        )
        OshiPhotoDecorationMarks(decoration: decoration, sprites: sprites)
            // 推しの写真の差し替え・出す推しの変更・推しの追加と削除・形・画面の倍率（缶バッジとチェキは外観も）が変わったら読み直す。
            // 読み直す間は今の画像を、その画像の形のまま出す。並べ方・濃さ・量は読み込みに関わらないので、切り替えやスライダーでは読み直さない
            .task(id: request) {
                let loaded = await Self.load(request, from: photos)
                guard !Task.isCancelled else {
                    return
                }
                sprites = loaded
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }

    /// 写真を並行して読み、形の画像にする（どちらもメインの外）。読めなかった写真は含めない。
    private static func load(_ request: LoadRequest, from photos: OshiPhotoLibrary) async -> OshiPhotoDecorationSprites {
        let images = await withTaskGroup(of: (String, CGImage?).self) { group in
            for source in request.photos {
                group.addTask {
                    let image = await photos.loadImage(fileName: source.fileName, maxPixelLength: request.decodePixelLength)
                    let sprite = image.flatMap {
                        OshiPhotoDecorationSprite.image(
                            from: $0,
                            shape: request.shape,
                            pixelLength: request.spritePixelLength,
                            tint: source.tint
                        )
                    }
                    return (source.fileName, sprite)
                }
            }
            var loaded: [String: CGImage] = [:]
            for await (fileName, image) in group {
                loaded[fileName] = image
            }
            return loaded
        }
        return OshiPhotoDecorationSprites(shape: request.shape, images: images)
    }
}

/// 読んだ飾りの画像（推しの写真のファイル名ごと）と、その画像の形。形を切り替えて読み直す間は、前の形の画像を前の形の大きさで描く。
nonisolated struct OshiPhotoDecorationSprites: Equatable, Sendable {
    /// 画像を作る推しの写真 1 枚（ファイル名と、缶バッジの輪・チェキのハートの色）。
    nonisolated struct Source: Equatable, Sendable {
        let fileName: String
        let tint: OshiPhotoDecorationSprite.Tint
    }

    /// 画像の形。
    let shape: OshiPhotoDecorationShape
    /// 推しの写真のファイル名ごとの、形の画像（形の外は透明）。
    let images: [String: CGImage]

    /// まだ何も読んでいない。
    static let empty = Self(shape: .default, images: [:])
}

/// 読んだ飾りの画像 `sprites` で、推しの写真の飾りを描く。地は描かない。
///
/// 写真のある推しがいないとき・読む前（`sprites` に無い）は、テーマの模様（出荷するテーマはハートと十字）を描く。
/// 読めなかった推しの写真は飛ばし、読めた推しの写真だけを順にくり返す。
/// 1 枚の `Canvas` に描き、まとめて濃さの不透明度にする（ちらす・チェキで重なっても、重なったところだけ濃くならない）。
/// 地はスクロールしないので、描き直すのは設定や画面の大きさが変わったときだけ。
struct OshiPhotoDecorationMarks: View {
    let decoration: OshiPhotoDecoration
    let sprites: OshiPhotoDecorationSprites

    @Environment(\.appTheme) private var theme

    var body: some View {
        let images = decoration.photoFileNames.compactMap { sprites.images[$0] }
        Group {
            if images.isEmpty {
                pattern
            } else {
                photoCanvas(images)
                    .opacity(decoration.opacity)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// テーマの模様（出荷するテーマはハートと十字）。
    private var pattern: some View {
        let ornament: AdaptiveColor? = switch theme.decoration.screenBackground {
        case .none:
            nil
        case let .crossesAndHearts(ornament):
            ornament
        }
        return Canvas { context, size in
            guard let ornament else {
                return
            }
            let color = ornament.color.opacity(AppTheme.ScreenBackground.markOpacity)
            var heart = context.resolve(Image(systemName: "heart.fill"))
            heart.shading = .color(color)
            for mark in CrossesAndHeartsPattern.placedMarks(in: size) {
                CrossesAndHeartsPattern.draw(mark, in: context, color: color, heart: heart)
            }
        }
    }

    /// 形の画像 `images` を、並べ方のとおりに置く。
    private func photoCanvas(_ images: [CGImage]) -> some View {
        let shape = sprites.shape
        return Canvas { context, size in
            let resolved = images.map { context.resolve(Image(decorative: $0, scale: 1).interpolation(.high)) }
            let items = OshiPhotoDecorationLayout.items(in: size, amount: decoration.amount, arrangement: decoration.arrangement)
            for item in items {
                let index = OshiPhotoDecorationLayout.photoIndex(row: item.row, column: item.column, count: resolved.count)
                let rect = OshiPhotoDecorationSprite.drawingRect(for: item.rect, shape: shape)
                guard item.rotation != 0 else {
                    context.draw(resolved[index], in: rect)
                    continue
                }
                var tilted = context
                tilted.translateBy(x: rect.midX, y: rect.midY)
                tilted.rotate(by: .degrees(item.rotation))
                tilted.draw(resolved[index], in: CGRect(x: -rect.width / 2, y: -rect.height / 2, width: rect.width, height: rect.height))
            }
        }
    }
}

/// Preview で使う推し（写真のある 2 人と、写真の無い 1 人）と、読んだ形の画像。
private enum OshiPhotoDecorationPreview {
    static let minato = "00000000-0000-0000-0000-000000000001.jpg"
    static let lumina = "00000000-0000-0000-0000-000000000002.jpg"

    static let oshis = [
        Oshi(name: "ミナト", color: .navy, photoFileName: minato),
        Oshi(name: "ひなた", color: .yellow),
        Oshi(name: "LUMINA", color: .pink, photoFileName: lumina)
    ]

    static func decoration(_ style: OshiPhotoDecorationStyle = .default) -> OshiPhotoDecoration {
        OshiPhotoDecoration(oshis: oshis, style: style)
    }

    static func sprites(_ shape: OshiPhotoDecorationShape = .circle) -> OshiPhotoDecorationSprites {
        let sources: [String: (CGImage?, OshiColor)] = [
            minato: (PhotoCropPreviewImage.make(width: 400, height: 400), .navy),
            lumina: (PhotoCropPreviewImage.make(width: 600, height: 400), .pink)
        ]
        let length = OshiPhotoDecorationSprite.pixelLength(of: shape, displayScale: 3)
        let images = sources.compactMapValues { image, color in
            image.flatMap {
                OshiPhotoDecorationSprite.image(
                    from: $0,
                    shape: shape,
                    pixelLength: length,
                    tint: OshiPhotoDecorationSprite.Tint(ring: color.text(in: .shipping).light, heart: color.rgb)
                )
            }
        }
        return OshiPhotoDecorationSprites(shape: shape, images: images)
    }
}

#Preview("推しの写真の飾り") {
    OshiPhotoDecorationMarks(decoration: OshiPhotoDecorationPreview.decoration(), sprites: OshiPhotoDecorationPreview.sprites())
        .background(AppTheme.shipping.palette.background.color)
        .ignoresSafeArea()
}

#Preview("埋め尽くす（ダーク）") {
    OshiPhotoDecorationMarks(
        decoration: OshiPhotoDecorationPreview.decoration(OshiPhotoDecorationStyle(opacity: 0.8, amount: 1)),
        sprites: OshiPhotoDecorationPreview.sprites()
    )
    .background(AppTheme.shipping.palette.background.color)
    .ignoresSafeArea()
    .preferredColorScheme(.dark)
}

#Preview("形（ならべる）") {
    VStack(spacing: 0) {
        ForEach(OshiPhotoDecorationShape.allCases) { shape in
            OshiPhotoDecorationMarks(
                decoration: OshiPhotoDecorationPreview.decoration(OshiPhotoDecorationStyle(opacity: 1, amount: 0.5, shape: shape)),
                sprites: OshiPhotoDecorationPreview.sprites(shape)
            )
        }
    }
    .background(AppTheme.shipping.palette.background.color)
    .ignoresSafeArea()
}

#Preview("チェキをちらす（埋め尽くす）") {
    OshiPhotoDecorationMarks(
        decoration: OshiPhotoDecorationPreview.decoration(
            OshiPhotoDecorationStyle(opacity: 0.6, amount: 1, shape: .cheki, arrangement: .scatter)
        ),
        sprites: OshiPhotoDecorationPreview.sprites(.cheki)
    )
    .background(AppTheme.shipping.palette.background.color)
    .ignoresSafeArea()
}

#Preview("背景の写真の上にハートをちらす") {
    ZStack {
        AppearanceBackgroundPhotoLayers(
            image: PhotoCropPreviewImage.make(width: 900, height: 1_950),
            style: .default,
            isDecorated: true
        )
        OshiPhotoDecorationMarks(
            decoration: OshiPhotoDecorationPreview.decoration(OshiPhotoDecorationStyle(amount: 0.6, shape: .heart, arrangement: .scatter)),
            sprites: OshiPhotoDecorationPreview.sprites(.heart)
        )
    }
    .ignoresSafeArea()
}

#Preview("写真のある推しがいない（今の模様）") {
    OshiPhotoDecorationLayer(oshis: [Oshi(name: "ミナト", color: .navy)], style: .default)
        .background(AppTheme.shipping.palette.background.color)
        .ignoresSafeArea()
}

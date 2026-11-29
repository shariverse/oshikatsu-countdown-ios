//
//  HomeCardAppearance.swift
//  OshiCon
//

import SwiftUI

extension EnvironmentValues {
    /// ホームのカードの見た目（Plus の着せ替え。`AppearanceRendering.card`）。ホーム（`HomeScreen`）と着せ替えの見本のホーム（`AppearanceHomePreview`）だけが入れる。
    /// 既定は今までの見た目（推し色・一覧のカードは透かさない）なので、ほかの画面は変わらない。
    @Entry var appearanceCardStyle: AppearanceCardStyle = .default
}

/// 先頭の予定のカード（チケット）の地。見た目（`AppearanceCardLook`。推しの写真の無い予定は推し色に戻したもの）で描き分け、カードの形で切る。
///
/// - 推し色: 推し色の塗り
/// - ガラス: 後ろをぼかし（`Material`）、推し色の塗りを透け具合に応じて薄くして、白い文字が読める濃さの黒を重ねる（`AppearanceCardContrast`）
/// - 推しの写真: 推しの写真を敷き（読むまでと読めないときは推し色）、白い文字が読める濃さのグラデーションを重ねる
struct FeaturedCardGround<CardShape: Shape>: View {
    let look: AppearanceCardLook
    let color: OshiColor
    let oshi: Oshi?
    let transparency: Double
    let shape: CardShape

    var body: some View {
        ZStack {
            switch look {
            case .oshiColor:
                color.fill
            case .glass:
                Rectangle()
                    .fill(.ultraThinMaterial)
                color.fill
                    .opacity(AppearanceCardContrast.glassFillOpacity(transparency: transparency))
                Color.black
                    .opacity(AppearanceCardContrast.glassShadeOpacity(color: color, transparency: transparency))
            case .oshiPhoto:
                color.fill
                if let oshi {
                    AppearanceCardOshiPhoto(oshi: oshi)
                }
                LinearGradient(
                    colors: AppearanceCardContrast.photoShadeStops.map { AppearanceCardContrast.photoShadeColor.color.opacity($0) },
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .clipShape(shape)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// 推しの写真を、カードを埋めるように敷く（`AppearanceCardPhotoFraming`）。読むまでと、写真が無い・読めないときは何も描かない（下の地が見える）。
/// 先頭の予定のカードと、着せ替えの画面の「カード」のタブの見本で使う。
struct AppearanceCardOshiPhoto: View {
    let oshi: Oshi
    var photos = OshiPhotoLibrary.shared

    /// 読む写真の長い辺の上限（pt）。ホームの中身の幅の上限（720pt）に合わせる。
    private static let maximumSide: CGFloat = 720

    @Environment(\.displayScale) private var displayScale
    @State private var photo: CGImage?

    var body: some View {
        GeometryReader { proxy in
            if let photo {
                let frame = AppearanceCardPhotoFraming.frame(
                    imageSize: CGSize(width: photo.width, height: photo.height),
                    in: proxy.size
                )
                Image(decorative: photo, scale: 1)
                    .resizable()
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
            }
        }
        .clipped()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        .task(id: oshi.photoFileName) {
            guard let fileName = oshi.photoFileName else {
                photo = nil
                return
            }
            let length = Int((Self.maximumSide * displayScale).rounded(.up))
            // 読み終えるまで前の写真を出したままにする（推しの写真を差し替えたときに、地の色に戻らないように）
            photo = await photos.loadImage(fileName: fileName, maxPixelLength: length)
        }
    }
}

extension View {
    /// カードの縁取り。`isSingleLine` が false ならテーマの縁取り（`themeCardBorder(_:)`）のまま。
    /// true（透かす・写真を敷くカード）なら、デザインに合わせて外の線だけにする（内の細い線は、透けた後ろや写真の上でうるさいため）。
    func appearanceCardBorder(_ shape: some InsettableShape, isSingleLine: Bool) -> some View {
        modifier(AppearanceCardBorderModifier(shape: shape, isSingleLine: isSingleLine))
    }
}

/// 透かす・写真を敷くカードの外の線の太さ（テーマの二重の線の外の線と同じ）。
private let appearanceCardOuterLineWidth: CGFloat = 1.5

private struct AppearanceCardBorderModifier<CardShape: InsettableShape>: ViewModifier {
    let shape: CardShape
    let isSingleLine: Bool

    @Environment(\.appTheme) private var theme

    func body(content: Content) -> some View {
        if isSingleLine, case let .doubleLine(color) = theme.decoration.cardBorder {
            content.overlay {
                shape.strokeBorder(color.color, lineWidth: appearanceCardOuterLineWidth)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        } else {
            content.themeCardBorder(shape)
        }
    }
}

/// 透かした一覧のカード（`HomeSection`）の地。後ろをぼかし（`Material`）、カードの地の色を、本文と補助テキストが読める濃さで重ねる
/// （`AppearanceCardContrast.listSurfaceOpacity`）。
struct TranslucentListGround<CardShape: Shape>: View {
    let transparency: Double
    let shape: CardShape

    @Environment(\.appTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let opacity = AppearanceCardContrast.listSurfaceOpacity(transparency: transparency, in: theme, isDark: colorScheme == .dark)
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
            theme.palette.surface.color
                .opacity(opacity)
        }
        .clipShape(shape)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

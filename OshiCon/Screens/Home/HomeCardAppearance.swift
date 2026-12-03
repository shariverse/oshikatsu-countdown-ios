//
//  HomeCardAppearance.swift
//  OshiCon
//

import SwiftUI

extension EnvironmentValues {
    /// ホームのカードの見た目（Plus の着せ替え。`AppearanceRendering.card`）。ホーム（`HomeScreen`）と着せ替えの見本のホーム（`AppearanceHomePreview`）だけが入れる。
    /// 既定は今までの見た目（推し色・一覧のカードは透かさない）なので、ほかの画面は変わらない。
    @Entry var appearanceCardStyle: AppearanceCardStyle = .default
    /// 透かすカード（ガラスの先頭のカード・透かした一覧のカード）の後ろに映すホームの地。地を敷く画面（`appearanceHomeBackground`）が入れる。
    @Entry var appearanceCardBackdrop: AppearanceCardBackdrop?
}

/// 透かすカードの後ろに映す、ホームの地（着せ替えの背景の写真・飾り・テーマの模様）と、それを描いている範囲。
///
/// `Material` は後ろを強くぼかして灰色・白の膜を重ねるので、後ろの写真の色が混ざって濁る（くすんで見える）。
/// そのため `Material` は使わず、同じ地をカードの中に同じ位置で描き直して、小さくぼかす（`AppearanceCardBackdropView`）。
nonisolated struct AppearanceCardBackdrop: Sendable {
    /// 地とカードの位置を測る座標の名前。地を敷く画面が、地とカードを含む View に付ける。
    static let coordinateSpaceName = "appearanceCardBackdrop"

    let rendering: AppearanceRendering
    /// 飾りに使う推し（並びの順）。
    let oshis: [Oshi]
    /// 背景の写真の置き場所（`AppearanceStore.photos`）。
    let photos: OshiPhotoLibrary
    /// 地を描いている範囲（`coordinateSpaceName` の座標）。
    let frame: CGRect
}

extension View {
    /// ホームの地（着せ替え。`AppearanceScreenBackground`）を敷き、透かすカードがその地を後ろに映せるようにする（`\.appearanceCardBackdrop`）。
    /// ホーム（`HomeScreen`）では画面の端まで（`ignoresSafeArea` が true）、着せ替えの見本のホーム（`AppearanceHomePreview`）では見本の枠に敷く。
    func appearanceHomeBackground(
        rendering: AppearanceRendering,
        oshis: [Oshi],
        photos: OshiPhotoLibrary,
        ignoresSafeArea: Bool
    ) -> some View {
        modifier(AppearanceHomeBackgroundModifier(rendering: rendering, oshis: oshis, photos: photos, ignoresSafeArea: ignoresSafeArea))
    }
}

private struct AppearanceHomeBackgroundModifier: ViewModifier {
    let rendering: AppearanceRendering
    let oshis: [Oshi]
    let photos: OshiPhotoLibrary
    let ignoresSafeArea: Bool

    /// 地を描いている範囲。回転・iPad の分割で変わる。
    @State private var frame = CGRect.zero

    func body(content: Content) -> some View {
        content
            .environment(
                \.appearanceCardBackdrop,
                AppearanceCardBackdrop(rendering: rendering, oshis: oshis, photos: photos, frame: frame)
            )
            .background {
                AppearanceScreenBackground(rendering: rendering, oshis: oshis, photos: photos)
                    .ignoresSafeArea(edges: ignoresSafeArea ? .all : [])
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .named(AppearanceCardBackdrop.coordinateSpaceName))
                    } action: { newFrame in
                        frame = newFrame
                    }
            }
            .coordinateSpace(.named(AppearanceCardBackdrop.coordinateSpaceName))
    }
}

/// 透かすカードの後ろ。カードの位置に合わせてホームの地（`\.appearanceCardBackdrop`）を描き直し、`blurRadius` だけぼかす。
/// 地が無い（地を敷く画面の外・測る前）ときは、テーマの地（`ThemeScreenBackground`）をぼかす。いつも不透明で、カードの形で切るのは置く側。
///
/// 描き直す地はぼかすので、写真と飾りは 1 倍の大きさで読む（`displayScale` を 1 にする。読む画素と覚える画素を減らす）。
/// ぼかしが端で薄くならないよう、カードより一回り大きく描いてからぼかす。
struct AppearanceCardBackdropView: View {
    let blurRadius: CGFloat

    @Environment(\.appearanceCardBackdrop) private var backdrop
    @Environment(\.appTheme) private var theme

    var body: some View {
        ZStack {
            theme.palette.background.color
            GeometryReader { proxy in
                let margin = blurRadius * 3
                let card = proxy.frame(in: .named(AppearanceCardBackdrop.coordinateSpaceName))
                Group {
                    if let backdrop, !backdrop.frame.isEmpty {
                        AppearanceScreenBackground(rendering: backdrop.rendering, oshis: backdrop.oshis, photos: backdrop.photos)
                            .frame(width: backdrop.frame.width, height: backdrop.frame.height)
                            .offset(x: backdrop.frame.minX - card.minX + margin, y: backdrop.frame.minY - card.minY + margin)
                            .environment(\.displayScale, 1)
                    } else {
                        ThemeScreenBackground()
                    }
                }
                .frame(width: proxy.size.width + margin * 2, height: proxy.size.height + margin * 2, alignment: .topLeading)
                .clipped()
                .blur(radius: blurRadius)
                .offset(x: -margin, y: -margin)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

extension View {
    /// ガラスのカードの塗り。この View（ぼかした後ろ）を白へ寄せてから、推し色の塗りを掛け合わせる（乗算。`AppearanceCardContrast.glassGround`）。
    /// どのチャンネルも推し色の塗りより明るくならないので、上の白い文字は推し色の塗りの上と同じだけ読める。この View は不透明であること。
    func appearanceGlassTint(color: OshiColor, transparency: Double) -> some View {
        overlay {
            Color.white
                .opacity(AppearanceCardContrast.glassLiftOpacity(transparency: transparency))
        }
        .overlay {
            color.fill
                .blendMode(.multiply)
        }
        // 掛け合わせるのは、この View の中だけ（カードの外の地に掛けない）
        .compositingGroup()
    }
}

/// 先頭の予定のカード（チケット）の地。見た目（`AppearanceCardLook`。推しの写真の無い予定は推し色に戻したもの）で描き分け、カードの形で切る。
///
/// - 推し色: 推し色の塗り
/// - ガラス: 後ろ（ホームの地）を小さくぼかして映し（`AppearanceCardBackdropView`）、推し色の塗りを掛け合わせる（`appearanceGlassTint`）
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
                AppearanceCardBackdropView(blurRadius: AppearanceCardContrast.glassBlurRadius)
                    .appearanceGlassTint(color: color, transparency: transparency)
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

/// 透かした一覧のカード（`HomeSection`）の地。後ろ（ホームの地）を小さくぼかして映し（`AppearanceCardBackdropView`）、
/// カードの地の色を、本文と補助テキストが読める濃さで重ねる（`AppearanceCardContrast.listSurfaceOpacity`）。
struct TranslucentListGround<CardShape: Shape>: View {
    let transparency: Double
    let shape: CardShape

    @Environment(\.appTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let opacity = AppearanceCardContrast.listSurfaceOpacity(transparency: transparency, in: theme, isDark: colorScheme == .dark)
        ZStack {
            AppearanceCardBackdropView(blurRadius: AppearanceCardContrast.listBlurRadius)
            theme.palette.surface.color
                .opacity(opacity)
        }
        .clipShape(shape)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

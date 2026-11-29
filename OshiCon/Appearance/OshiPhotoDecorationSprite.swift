//
//  OshiPhotoDecorationSprite.swift
//  OshiCon
//

import CoreGraphics
import Foundation

/// 飾りの推しの写真 1 枚を、形（`OshiPhotoDecorationShape`）にした画像（スプライト）にする規則。
///
/// 量を増やすと写真が数百になるので、描くたびに切り抜いたり枠や影を描いたりせず、写真を読むときに推しの写真ごとに 1 回だけ、
/// 形・枠・ツヤ・影まで描いた画像を作る（メインアクターの外）。描くときは、その画像を枠に合わせて置くだけにする。
///
/// 画像は正方形で、まん中に飾りの枠（`OshiPhotoDecorationLayout.Item.rect`）があり、まわりに影の分の余白（`margin(of:)`）がある。
/// 描く範囲は `drawingRect(for:shape:)`。
nonisolated enum OshiPhotoDecorationSprite {
    /// 缶バッジの輪とチェキのハートの色。
    nonisolated struct Tint: Equatable, Sendable {
        /// 缶バッジの輪の色。ホームの缶バッジと同じく、推し色を地の上の線に使う色（`OshiColor.text(in:)`）。
        let ring: RGBColor
        /// チェキのハートの色（推し色の塗り。`OshiColor.fill`）。
        let heart: RGBColor

        /// 推し色を使わない形（丸・ハート・星）で渡す色。
        static let unused = Self(ring: .white, heart: .white)
    }

    /// 缶バッジの、輪の太さの枠の一辺に対する割合（ホームの缶バッジ `CanBadgeLayout.ringWidth` と同じ 1/16）。
    static let canBadgeRingFraction: CGFloat = 1 / 16
    /// チェキの枠の幅の、高さに対する割合（ホームのチェキ `ChekiPhotoLayout` と同じ 84:106）。
    static let chekiAspectRatio: CGFloat = 84 / 106
    /// 星の、内側の角の半径の外側の角の半径に対する割合。
    static let starInnerRadiusFraction: CGFloat = 0.45

    /// 影の分、画像を枠より広げる割合（枠の一辺に対する片側の割合）。影の無い形（丸・ハート・星）は 0。
    static func margin(of shape: OshiPhotoDecorationShape) -> CGFloat {
        switch shape {
        case .circle, .heart, .star:
            0
        case .canBadge, .cheki:
            0.14
        }
    }

    /// 推し色（缶バッジの輪・チェキのハート）を使う形か。使わない形は、外観（ライト・ダーク）が変わっても作り直さない。
    static func usesTint(_ shape: OshiPhotoDecorationShape) -> Bool {
        switch shape {
        case .circle, .heart, .star:
            false
        case .canBadge, .cheki:
            true
        }
    }

    /// 形 `shape` の画像の一辺（画素）。写真を読む大きさ（`OshiPhotoDecoration.decodePixelLength`）に、影の分の余白を足す。
    static func pixelLength(of shape: OshiPhotoDecorationShape, displayScale: CGFloat) -> Int {
        let slot = CGFloat(OshiPhotoDecoration.decodePixelLength(displayScale: displayScale))
        return Int((slot * (1 + 2 * margin(of: shape))).rounded(.up))
    }

    /// 枠 `slot`（飾りの正方形の枠）に形 `shape` の画像を描く範囲。影の分の余白だけ、枠より広い。
    static func drawingRect(for slot: CGRect, shape: OshiPhotoDecorationShape) -> CGRect {
        let margin = margin(of: shape)
        return slot.insetBy(dx: -slot.width * margin, dy: -slot.height * margin)
    }

    /// 一辺 `slotLength` の枠の中に描く形の大きさ。チェキだけ縦長（高さは枠の一辺、幅はその 84/106）で、ほかは枠いっぱい。
    static func contentSize(of shape: OshiPhotoDecorationShape, slotLength: CGFloat) -> CGSize {
        switch shape {
        case .circle, .heart, .star, .canBadge:
            CGSize(width: slotLength, height: slotLength)
        case .cheki:
            CGSize(width: slotLength * chekiAspectRatio, height: slotLength)
        }
    }

    /// 写真 `photo` を形 `shape` にした、一辺 `pixelLength` の正方形の画像（形の外は透明）。作れなければ nil。
    ///
    /// - 丸・ハート・星: 写真の中央で形を覆い、形で切り抜く
    /// - 缶バッジ: 丸い写真に、推し色の輪（`tint.ring`）・左上のツヤ・下への薄い影（ホームの缶バッジと同じ見た目）
    /// - チェキ: 白い枠の中に写真、下の余白の右に推し色のハート（`tint.heart`）、薄い縁と下への影（ホームのチェキと同じ見た目）
    static func image(from photo: CGImage, shape: OshiPhotoDecorationShape, pixelLength: Int, tint: Tint = .unused) -> CGImage? {
        guard pixelLength > 0, photo.width > 0, photo.height > 0 else {
            return nil
        }
        let colorSpace = photo.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: pixelLength,
            height: pixelLength,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        let length = CGFloat(pixelLength)
        // 形の座標を画面と同じ向き（左上が原点・下が正）で書けるよう、上下を返す
        context.translateBy(x: 0, y: length)
        context.scaleBy(x: 1, y: -1)
        context.interpolationQuality = .high
        let slotLength = length / (1 + 2 * margin(of: shape))
        let size = contentSize(of: shape, slotLength: slotLength)
        let content = CGRect(x: (length - size.width) / 2, y: (length - size.height) / 2, width: size.width, height: size.height)
        switch shape {
        case .circle:
            drawPhoto(photo, filling: content, clippedTo: CGPath(ellipseIn: content, transform: nil), in: context)
        case .heart:
            let path = heartPath(in: content)
            drawPhoto(photo, filling: path.boundingBoxOfPath, clippedTo: path, in: context)
        case .star:
            let path = starPath(in: content)
            drawPhoto(photo, filling: path.boundingBoxOfPath, clippedTo: path, in: context)
        case .canBadge:
            drawCanBadge(photo, in: content, slotLength: slotLength, ring: tint.ring, context: context)
        case .cheki:
            drawCheki(photo, in: content, slotLength: slotLength, heart: tint.heart, context: context)
        }
        return context.makeImage()
    }

    /// 一辺 `pixelLength` の、色 `color` の 1 色の画像。推しの写真が無いときの、形の選択肢の見本に使う。
    static func solidImage(color: RGBColor, pixelLength: Int) -> CGImage? {
        guard pixelLength > 0,
              let context = CGContext(
                  data: nil,
                  width: pixelLength,
                  height: pixelLength,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }
        context.setFillColor(cgColor(color))
        context.fill(CGRect(x: 0, y: 0, width: pixelLength, height: pixelLength))
        return context.makeImage()
    }

    // MARK: - 形

    /// 枠 `rect` に収まるハート（縦横比を保ち、まん中に置く）。形はアプリアイコンのハート（`AppIconHeart`）と同じ。座標は左上が原点。
    static func heartPath(in rect: CGRect) -> CGPath {
        // アイコンのハートは 1024 四方の中で x 212〜812、y 226〜806 にある
        let source = CGRect(x: 212, y: 226, width: 600, height: 580)
        let scale = min(rect.width / source.width, rect.height / source.height)
        let origin = CGPoint(
            x: rect.midX - source.width * scale / 2 - source.minX * scale,
            y: rect.midY - source.height * scale / 2 - source.minY * scale
        )
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + x * scale, y: origin.y + y * scale)
        }
        let path = CGMutablePath()
        path.move(to: point(512, 806))
        path.addCurve(to: point(212, 412), control1: point(470, 776), control2: point(212, 604))
        path.addCurve(to: point(392, 226), control1: point(212, 302), control2: point(294, 226))
        path.addCurve(to: point(512, 296), control1: point(448, 226), control2: point(492, 254))
        path.addCurve(to: point(632, 226), control1: point(532, 254), control2: point(576, 226))
        path.addCurve(to: point(812, 412), control1: point(730, 226), control2: point(812, 302))
        path.addCurve(to: point(512, 806), control1: point(812, 604), control2: point(554, 776))
        path.closeSubpath()
        return path
    }

    /// 枠 `rect` に収まる五芒星（角を上に向け、外形をまん中に置く）。座標は左上が原点。
    static func starPath(in rect: CGRect) -> CGPath {
        let outerAngle = CGFloat.pi / 10
        let innerAngle = CGFloat.pi / 5
        // 外形の幅は 2R·cos18°、高さは R(1 + cos36°)
        let radius = min(rect.width / (2 * cos(outerAngle)), rect.height / (1 + cos(innerAngle)))
        let center = CGPoint(x: rect.midX, y: rect.midY + radius * (1 - cos(innerAngle)) / 2)
        let path = CGMutablePath()
        for index in 0..<10 {
            let angle = -CGFloat.pi / 2 + CGFloat(index) * innerAngle
            let distance = index.isMultiple(of: 2) ? radius : radius * starInnerRadiusFraction
            let point = CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance)
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }

    // MARK: - 描き方

    /// 写真 `photo` で枠 `frame` を覆い（縦横比を保ち、中央に置く）、`clip` で切り抜いて描く。
    private static func drawPhoto(_ photo: CGImage, filling frame: CGRect, clippedTo clip: CGPath, in context: CGContext) {
        context.saveGState()
        context.addPath(clip)
        context.clip()
        let rect = OshiPhotoDecoration.imageRect(imageSize: CGSize(width: photo.width, height: photo.height), filling: frame)
        // 上下を返した座標のまま描くと写真が逆さになるので、描く範囲の中で返し直す
        context.translateBy(x: 0, y: rect.minY + rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(photo, in: rect)
        context.restoreGState()
    }

    /// sRGB の色 `color` の CGColor。
    private static func cgColor(_ color: RGBColor) -> CGColor {
        CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: 1)
    }

    /// 下へ落とす薄い影を付ける。影の向きと大きさは上下を返す前の画素で決まるので、下へは負の向きにする。
    private static func setShadow(in context: CGContext, offset: CGFloat, blur: CGFloat) {
        context.setShadow(offset: CGSize(width: 0, height: -offset), blur: blur, color: CGColor(gray: 0, alpha: 0.3))
    }

    /// 缶バッジ: 影を落とした丸に写真を入れ、推し色の輪で縁取り、左上にツヤを置く（`canBadgeStyle(color:size:)` と同じ割合）。
    private static func drawCanBadge(_ photo: CGImage, in content: CGRect, slotLength: CGFloat, ring: RGBColor, context: CGContext) {
        context.saveGState()
        setShadow(in: context, offset: slotLength * 0.04, blur: slotLength * 0.08)
        context.setFillColor(cgColor(ring))
        context.fillEllipse(in: content)
        context.restoreGState()

        drawPhoto(photo, filling: content, clippedTo: CGPath(ellipseIn: content, transform: nil), in: context)

        let ringWidth = content.width * canBadgeRingFraction
        context.setStrokeColor(cgColor(ring))
        context.setLineWidth(ringWidth)
        context.strokeEllipse(in: content.insetBy(dx: ringWidth / 2, dy: ringWidth / 2))

        // ツヤ: 左上の楕円を -24° 傾け、上から下へ透明にする（`CanBadgeLayout.glossFrame`）
        let gloss = CGRect(
            x: content.minX + content.width * 0.16,
            y: content.minY + content.height * 0.09,
            width: content.width * 0.42,
            height: content.height * 0.26
        )
        context.saveGState()
        context.addEllipse(in: content)
        context.clip()
        context.translateBy(x: gloss.midX, y: gloss.midY)
        context.rotate(by: -24 * .pi / 180)
        let local = CGRect(x: -gloss.width / 2, y: -gloss.height / 2, width: gloss.width, height: gloss.height)
        context.addEllipse(in: local)
        context.clip()
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [CGColor(gray: 1, alpha: 0.55), CGColor(gray: 1, alpha: 0)] as CFArray,
            locations: [0, 1]
        ) {
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: local.minY), end: CGPoint(x: 0, y: local.maxY), options: [])
        }
        context.restoreGState()
    }

    /// チェキ: 影を落とした白い枠（角は少し丸い。ごく薄い縁）に写真を入れ、下の余白の右に推し色のハートを置く（`ChekiPhotoLayout` と同じ割合）。
    private static func drawCheki(_ photo: CGImage, in content: CGRect, slotLength: CGFloat, heart: RGBColor, context: CGContext) {
        let width = content.width
        let border = width * 5 / 84
        let bottomBorder = width * 17 / 84
        let cornerRadius = width * 3 / 84
        let frame = CGPath(roundedRect: content, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

        context.saveGState()
        setShadow(in: context, offset: slotLength * 0.035, blur: slotLength * 0.08)
        context.addPath(frame)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fillPath()
        context.restoreGState()

        let lineWidth = max(width / 168, 1)
        context.addPath(CGPath(
            roundedRect: content.insetBy(dx: lineWidth / 2, dy: lineWidth / 2),
            cornerWidth: cornerRadius,
            cornerHeight: cornerRadius,
            transform: nil
        ))
        context.setStrokeColor(CGColor(gray: 0, alpha: 0.12))
        context.setLineWidth(lineWidth)
        context.strokePath()

        let photoRect = CGRect(
            x: content.minX + border,
            y: content.minY + border,
            width: width - border * 2,
            height: content.height - border - bottomBorder
        )
        drawPhoto(photo, filling: photoRect, clippedTo: CGPath(rect: photoRect, transform: nil), in: context)

        let heartSize = bottomBorder * 0.65
        let heartRect = CGRect(
            x: content.maxX - border - heartSize,
            y: content.maxY - (bottomBorder - heartSize) / 2 - heartSize,
            width: heartSize,
            height: heartSize
        )
        context.addPath(heartPath(in: heartRect))
        context.setFillColor(cgColor(heart))
        context.fillPath()
    }
}

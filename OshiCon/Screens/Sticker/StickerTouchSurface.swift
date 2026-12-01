//
//  StickerTouchSurface.swift
//  OshiCon
//

import SwiftUI
import UIKit

/// 手直しの面で、1 本指で塗る・2 本指で拡大と移動を受ける透明な面。
///
/// SwiftUI の手の動き（`DragGesture`・`MagnifyGesture`）では、2 本指の移動が取れず、2 本目の指が触れたときに 1 本指の筆を止められないので、UIKit の手の動きで受ける。
/// 2 本指の操作を始めたら、塗っている途中の筆跡は捨てる（`onPaintCancel`）。
struct StickerTouchSurface: UIViewRepresentable {
    /// 1 本指で塗り始めた（面の座標）。
    let onPaintBegan: (CGPoint) -> Void
    /// 1 本指で塗っている（面の座標）。
    let onPaintChanged: (CGPoint) -> Void
    /// 1 本指で塗り終えた。
    let onPaintEnded: () -> Void
    /// 2 本指の操作を始めたので、塗っている途中の筆跡を捨てる。
    let onPaintCancel: () -> Void
    /// 2 本指の操作。拡大の倍率（始めたときからの倍）・移動（始めたときからの pt）・指の中心（面の座標）。終えたら `isEnded` が true。
    let onZoom: (_ scale: CGFloat, _ translation: CGSize, _ isEnded: Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(surface: self)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true
        let paint = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.paint(_:)))
        paint.maximumNumberOfTouches = 1
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinch(_:)))
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:)))
        pan.minimumNumberOfTouches = 2
        pan.maximumNumberOfTouches = 2
        for recognizer in [paint, pinch, pan] {
            recognizer.delegate = context.coordinator
            view.addGestureRecognizer(recognizer)
        }
        context.coordinator.paintRecognizer = paint
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.surface = self
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var surface: StickerTouchSurface
        weak var paintRecognizer: UIPanGestureRecognizer?
        private var scale: CGFloat = 1
        private var translation = CGSize.zero
        private var isZooming = false
        private var isPainting = false

        init(surface: StickerTouchSurface) {
            self.surface = surface
        }

        @objc func paint(_ recognizer: UIPanGestureRecognizer) {
            guard let view = recognizer.view, !isZooming else {
                return
            }
            let location = recognizer.location(in: view)
            switch recognizer.state {
            case .began:
                isPainting = true
                surface.onPaintBegan(location)
            case .changed:
                surface.onPaintChanged(location)
            case .ended:
                isPainting = false
                surface.onPaintEnded()
            case .cancelled, .failed:
                isPainting = false
                surface.onPaintCancel()
            default:
                break
            }
        }

        @objc func pinch(_ recognizer: UIPinchGestureRecognizer) {
            scale = recognizer.scale
            report(recognizer)
        }

        @objc func pan(_ recognizer: UIPanGestureRecognizer) {
            let point = recognizer.translation(in: recognizer.view)
            translation = CGSize(width: point.x, height: point.y)
            report(recognizer)
        }

        /// 動いている 2 本指の手の動き（拡大・移動）。両方が終わったら、操作を終える。
        private var activeZoomRecognizers = Set<ObjectIdentifier>()

        private func report(_ recognizer: UIGestureRecognizer) {
            switch recognizer.state {
            case .began:
                activeZoomRecognizers.insert(ObjectIdentifier(recognizer))
            case .ended, .cancelled, .failed:
                activeZoomRecognizers.remove(ObjectIdentifier(recognizer))
            default:
                break
            }
            if !isZooming, !activeZoomRecognizers.isEmpty {
                isZooming = true
                if isPainting {
                    isPainting = false
                    surface.onPaintCancel()
                    // 1 本指の筆を止める（2 本指を離すまで塗らない）
                    paintRecognizer?.isEnabled = false
                    paintRecognizer?.isEnabled = true
                }
            }
            guard isZooming else {
                return
            }
            let isEnded = activeZoomRecognizers.isEmpty
            surface.onZoom(scale, translation, isEnded)
            if isEnded {
                isZooming = false
                scale = 1
                translation = .zero
            }
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            // 拡大と 2 本指の移動は一緒に受ける。1 本指の筆はほかと一緒に受けない
            gestureRecognizer !== paintRecognizer && otherGestureRecognizer !== paintRecognizer
        }
    }
}

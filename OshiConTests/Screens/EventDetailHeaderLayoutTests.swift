//
//  EventDetailHeaderLayoutTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import SwiftUI
import Testing

struct EventDetailHeaderLayoutTests {
    @Test("縦が狭いときだけ写真を低くする")
    func layoutForSizeClass() {
        #expect(EventDetailHeaderLayout.layout(isVerticallyCompact: false) == .regular)
        #expect(EventDetailHeaderLayout.layout(isVerticallyCompact: true) == .compact)
        #expect(EventDetailHeaderLayout.regular.photoHeight == 300)
        #expect(EventDetailHeaderLayout.compact.photoHeight == 140)
    }

    @Test("中身のカードは写真の下端に 28pt 重ね、写真はその上端までの下半分で地へ溶かす")
    func regularFade() {
        let layout = EventDetailHeaderLayout.regular
        #expect(layout.contentTop == 272)
        #expect(layout.fadeStart == 136)
    }

    @Test("横向きの iPhone でも、見えている写真の下半分で溶かす")
    func compactFade() {
        let layout = EventDetailHeaderLayout.compact
        #expect(layout.contentTop == 112)
        #expect(layout.fadeStart == 56)
    }

    @Test(
        "写真は溶け始める所まで不透明で、中身のカードの上端で透明になる（カードの文字の後ろに写真が残らない）",
        arguments: [EventDetailHeaderLayout.regular, .compact, EventDetailHeaderLayout(photoHeight: 200)]
    )
    func fadeStops(layout: EventDetailHeaderLayout) {
        let stops = layout.fadeStops
        #expect(stops.count == 3)
        #expect(stops.map(\.location) == [0, layout.fadeStart / layout.photoHeight, layout.contentTop / layout.photoHeight])
        #expect(stops.map(\.color) == [.black, .black, .clear])
        // 位置は上から下へ並び、写真の中に収まる
        #expect(stops.map(\.location) == stops.map(\.location).sorted())
        #expect(stops.allSatisfy { (0...1).contains($0.location) })
        // 溶けきる所は写真の下端より上（中身のカードの上端）
        #expect(stops[2].location < 1)
    }

    @Test("写真がカードの重なりより低いときも、位置は 0〜1 に収まる")
    func shortPhoto() {
        let layout = EventDetailHeaderLayout(photoHeight: 20)
        #expect(layout.contentTop == 0)
        #expect(layout.fadeStart == 0)
        #expect(layout.fadeStops.allSatisfy { (0...1).contains($0.location) })
        #expect(EventDetailHeaderLayout(photoHeight: 0).fadeStops.map(\.color) == [.clear])
    }
}

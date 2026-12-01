//
//  HomeColumnLayoutTests.swift
//  OshiConTests
//

import Foundation
@testable import OshiCon
import Testing

struct HomeColumnLayoutTests {
    @Test("ホームの列は幅 720pt まで、内側の左右の余白は 16pt")
    func homeColumn() {
        #expect(HomeColumnLayout.home.maxWidth == 720)
        #expect(HomeColumnLayout.home.margin == 16)
    }

    @Test("列より狭い所（iPhone の縦向き）では、帯のはじめの位置は列の余白だけ空ける", arguments: [0, 320, 402, 440, 720] as [CGFloat])
    func narrowContainer(width: CGFloat) {
        #expect(HomeColumnLayout.home.contentInset(containerWidth: width) == 16)
    }

    @Test("列より広い所（iPad）では、真ん中に置いた列の中身の端にそろえる")
    func wideContainer() {
        let layout = HomeColumnLayout.home
        // 幅 1024pt なら、列の外が左右に 152pt ずつ、その内側に余白 16pt
        #expect(layout.contentInset(containerWidth: 1024) == 168)
        #expect(layout.contentInset(containerWidth: 721) == 16.5)
        // 帯の中身の幅（左右の余白を除く）は、列の中身の幅と同じ
        let width: CGFloat = 1366
        #expect(width - layout.contentInset(containerWidth: width) * 2 == layout.maxWidth - layout.margin * 2)
    }

    @Test("横向きの全画面の見本のように余白を足した列でも、足した分だけ内側にする")
    func widerMargin() {
        let layout = HomeColumnLayout(maxWidth: 720, margin: 16 + 62)
        #expect(layout.contentInset(containerWidth: 402) == 78)
        #expect(layout.contentInset(containerWidth: 956) == 196)
    }

    @Test("幅が測れない値（無限・NaN）でも、列の余白にする")
    func invalidWidth() {
        #expect(HomeColumnLayout.home.contentInset(containerWidth: .infinity) == 16)
        #expect(HomeColumnLayout.home.contentInset(containerWidth: .nan) == 16)
        #expect(HomeColumnLayout.home.contentInset(containerWidth: -10) == 16)
    }
}

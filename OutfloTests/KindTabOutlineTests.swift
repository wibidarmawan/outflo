//
//  KindTabOutlineTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 23/12/26.
//

import SwiftUI
import Testing
@testable import Outflo

/// Pins where the outline of the chosen Expenses/Income tab stands.
@Suite struct KindTabOutlineTests {
    private static let frame = CGRect(x: 0, y: 0, width: 400, height: 72)

    /// The outline filled down to the bottom of the frame, for asking which points are inside the tab.
    private func isInsideTab(x: CGFloat, position: CGFloat) -> Bool {
        KindTabOutline(position: position).path(in: Self.frame)
            .contains(CGPoint(x: x, y: Self.frame.midY))
    }

    @Test(arguments: [
        (CGFloat(0), CGFloat(100), CGFloat(300)),
        (CGFloat(1), CGFloat(300), CGFloat(100)),
        (CGFloat(0.5), CGFloat(200), CGFloat(50)),
    ])
    func surroundsOnlyTheChosenTab(position: CGFloat, inside: CGFloat, outside: CGFloat) {
        #expect(isInsideTab(x: inside, position: position))
        #expect(!isInsideTab(x: outside, position: position))
    }

    @Test func overshootStaysOnTheScreen() {
        let first = KindTabOutline(position: 0).path(in: Self.frame)
        let second = KindTabOutline(position: 1).path(in: Self.frame)
        #expect(KindTabOutline(position: -0.2).path(in: Self.frame) == first)
        #expect(KindTabOutline(position: 1.2).path(in: Self.frame) == second)
    }

    @Test(arguments: [CGFloat(0), 0.02, 0.5, 0.98, 1])
    func reachesBothEdgesOfTheScreen(position: CGFloat) {
        let bounds = KindTabOutline(position: position).path(in: Self.frame).boundingRect
        #expect(bounds.minX == Self.frame.minX - KindTabOutline.lineWidth)
        #expect(bounds.maxX == Self.frame.maxX + KindTabOutline.lineWidth)
        #expect(bounds.minY >= Self.frame.minY)
    }
}

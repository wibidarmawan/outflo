//
//  ReceiptStraighteningTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import CoreGraphics
import Testing
@testable import Data

@Suite struct ReceiptStraighteningTests {
    private static let textHeight = 0.03

    /// A piece of text whose baseline starts at (x, y) and follows `slope`.
    private func quad(_ text: String, x: Double, y: Double, width: Double = 0.2, slope: Double) -> TextQuad {
        TextQuad(
            text: text,
            topLeft: CGPoint(x: x, y: y + Self.textHeight),
            topRight: CGPoint(x: x + width, y: y + Self.textHeight + slope * width),
            bottomLeft: CGPoint(x: x, y: y),
            bottomRight: CGPoint(x: x + width, y: y + slope * width)
        )
    }

    /// Three rows of three columns on paper that leans by `slope`.
    private func receipt(slope: Double) -> [TextQuad] {
        [("AQUA", "1", "4.500", 0.80), ("ROTI", "2", "7.000", 0.76), ("KOPI", "3", "9.000", 0.72)]
            .flatMap { name, count, amount, y in
                [(name, 0.04), (count, 0.40), (amount, 0.76)].map { text, x in
                    quad(text, x: x, y: y + slope * x, slope: slope)
                }
            }
    }

    @Test(arguments: [-0.05, 0.05])
    func separatesRowsOfTiltedReceipt(slope: Double) {
        let fragments = ReceiptStraightening.fragments(from: receipt(slope: slope))
        #expect(ReceiptRowGrouping.rows(from: fragments) == ["AQUA 1 4.500", "ROTI 2 7.000", "KOPI 3 9.000"])
    }

    @Test func leavesLevelTextInPlace() throws {
        let fragments = ReceiptStraightening.fragments(from: [quad("TOTAL", x: 0.1, y: 0.5, slope: 0)])
        let box = try #require(fragments.first).box
        #expect(abs(box.minX - 0.1) < 0.0001)
        #expect(abs(box.minY - 0.5) < 0.0001)
        #expect(abs(box.height - Self.textHeight) < 0.0001)
    }

    @Test func shortCrookedTextDoesNotSetTheTilt() {
        let crooked = (0..<12).map { quad("x", x: 0.5, y: 0.05 * Double($0), width: 0.01, slope: 1) }
        let fragments = ReceiptStraightening.fragments(from: receipt(slope: 0) + crooked)
        #expect(ReceiptRowGrouping.rows(from: fragments).starts(with: ["AQUA 1 4.500", "ROTI 2 7.000", "KOPI 3 9.000"]))
    }

    @Test func noTextGivesNoFragments() {
        #expect(ReceiptStraightening.fragments(from: []).isEmpty)
    }
}

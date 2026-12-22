//
//  ReceiptRowGroupingTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import CoreGraphics
import Testing
@testable import Data

@Suite struct ReceiptRowGroupingTests {
    private static let textHeight = 0.04

    private func fragment(_ text: String, x: Double, y: Double) -> RecognizedFragment {
        RecognizedFragment(text: text, box: CGRect(x: x, y: y, width: 0.1, height: Self.textHeight))
    }

    @Test func joinsLabelAndAmountAcrossColumns() {
        let rows = ReceiptRowGrouping.rows(from: [
            fragment("TOTAL", x: 0.04, y: 0.33),
            fragment("TUNAI", x: 0.04, y: 0.26),
            fragment("12.765", x: 0.86, y: 0.33),
            fragment("50.000", x: 0.86, y: 0.26),
        ])
        #expect(rows == ["TOTAL 12.765", "TUNAI 50.000"])
    }

    @Test func keepsTiltedRowTogether() {
        let rows = ReceiptRowGrouping.rows(from: [
            fragment("AQUA", x: 0.04, y: 0.33),
            fragment("600ML", x: 0.40, y: 0.34),
            fragment("4.500", x: 0.86, y: 0.35),
        ])
        #expect(rows == ["AQUA 600ML 4.500"])
    }

    @Test func keepsCloseRowsApart() {
        let rows = ReceiptRowGrouping.rows(from: [
            fragment("SUBTOTAL", x: 0.04, y: 0.33),
            fragment("TOTAL", x: 0.04, y: 0.29),
        ])
        #expect(rows == ["SUBTOTAL", "TOTAL"])
    }

    @Test func noFragmentsGiveNoRows() {
        #expect(ReceiptRowGrouping.rows(from: []).isEmpty)
    }
}

//
//  ReceiptRowGrouping.swift
//  Data
//
//  Created by Wibi Darmawan on 22/12/26.
//

import CoreGraphics

/// One piece of recognized text and where it sits in the image.
struct RecognizedFragment: Equatable, Sendable {
    let text: String
    /// Normalized position with a lower-left origin, on level paper.
    let box: CGRect
}

/// Rebuilds a receipt's visual rows from text that Vision returns column by column.
enum ReceiptRowGrouping {
    /// How far apart two fragments of one row may sit, as a share of the smaller height.
    private static let rowTolerance: CGFloat = 0.5
    private static let fragmentSeparator = " "

    /// Returns one string per visual row, top to bottom, each read left to right.
    static func rows(from fragments: [RecognizedFragment]) -> [String] {
        var rows: [[RecognizedFragment]] = []
        for fragment in fragments.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let previous = rows.last?.last, isSameRow(previous, fragment) {
                rows[rows.count - 1].append(fragment)
            } else {
                rows.append([fragment])
            }
        }
        return rows.map(joinedText)
    }

    private static func isSameRow(_ first: RecognizedFragment, _ second: RecognizedFragment) -> Bool {
        let smallerHeight = min(first.box.height, second.box.height)
        return abs(first.box.midY - second.box.midY) <= smallerHeight * rowTolerance
    }

    private static func joinedText(_ row: [RecognizedFragment]) -> String {
        row.sorted { $0.box.minX < $1.box.minX }
            .map(\.text)
            .joined(separator: fragmentSeparator)
    }
}

//
//  ReceiptStraightening.swift
//  Data
//
//  Created by Wibi Darmawan on 22/12/26.
//

import CoreGraphics

/// One piece of recognized text with the corners of its tilted outline, in normalized lower-left coordinates.
struct TextQuad: Equatable, Sendable {
    let text: String
    let topLeft: CGPoint
    let topRight: CGPoint
    let bottomLeft: CGPoint
    let bottomRight: CGPoint

    /// How wide the text is, ignoring its tilt.
    var width: CGFloat { topRight.x - topLeft.x }
    /// How much the text rises for each unit it moves right.
    var slope: CGFloat { (topRight.y - topLeft.y) / width }
}

/// Levels the text of a tilted receipt, so that its rows can be told apart.
enum ReceiptStraightening {
    /// Returns every piece of text with its box moved to where it would sit on level paper.
    static func fragments(from quads: [TextQuad]) -> [RecognizedFragment] {
        let slope = paperSlope(of: quads)
        return quads.map { RecognizedFragment(text: $0.text, box: levelBox(of: $0, slope: slope)) }
    }

    /// The median slope, weighted by squared width: Vision reports short text as level even when the paper isn't.
    private static func paperSlope(of quads: [TextQuad]) -> CGFloat {
        let bySlope = quads.filter { $0.width > 0 }.sorted { $0.slope < $1.slope }
        let halfWeight = bySlope.reduce(0) { $0 + weight(of: $1) } / 2
        var weightSoFar: CGFloat = 0
        for quad in bySlope {
            weightSoFar += weight(of: quad)
            if weightSoFar >= halfWeight { return quad.slope }
        }
        return 0
    }

    private static func weight(of quad: TextQuad) -> CGFloat {
        quad.width * quad.width
    }

    private static func levelBox(of quad: TextQuad, slope: CGFloat) -> CGRect {
        let corners = [quad.topLeft, quad.topRight, quad.bottomLeft, quad.bottomRight]
            .map { CGPoint(x: $0.x, y: $0.y - slope * $0.x) }
        return corners.dropFirst().reduce(CGRect(origin: corners[0], size: .zero)) { box, corner in
            box.union(CGRect(origin: corner, size: .zero))
        }
    }
}

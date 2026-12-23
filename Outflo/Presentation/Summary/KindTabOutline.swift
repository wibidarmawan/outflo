//
//  KindTabOutline.swift
//  Outflo
//
//  Created by Wibi Darmawan on 23/12/26.
//

import SwiftUI

/// One line around the chosen of two tabs that runs on to both edges of the screen, joining the tab to what is below.
/// Its outer corners end a little below its frame.
nonisolated struct KindTabOutline: Shape {
    static let lineWidth: CGFloat = 2

    private static let tabCount: CGFloat = 2

    /// The chosen tab, from 0 (first) to 1 (second).
    var position: CGFloat

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // The sides at the edges of the screen are drawn just outside it.
        let area = rect.insetBy(dx: -Self.lineWidth, dy: 0)
        let top = area.minY + Self.lineWidth / 2
        let bottom = area.maxY
        // A spring may overshoot; the tab stays on the screen.
        let clampedPosition = min(max(position, 0), 1)
        let tabWidth = area.width / Self.tabCount
        let tabLeading = area.minX + clampedPosition * tabWidth
        let tabTrailing = tabLeading + tabWidth
        // No room beside the tab, no corners there.
        let leadingRadius = min(SurfaceRadius.card, (tabLeading - area.minX) / 2)
        let trailingRadius = min(SurfaceRadius.card, (area.maxX - tabTrailing) / 2)
        let tabRadius = SurfaceRadius.card

        var path = Path()
        path.move(to: CGPoint(x: area.minX, y: bottom + leadingRadius))
        path.addQuadCurve(
            to: CGPoint(x: area.minX + leadingRadius, y: bottom),
            control: CGPoint(x: area.minX, y: bottom)
        )
        path.addLine(to: CGPoint(x: tabLeading - leadingRadius, y: bottom))
        path.addQuadCurve(
            to: CGPoint(x: tabLeading, y: bottom - leadingRadius),
            control: CGPoint(x: tabLeading, y: bottom)
        )
        path.addLine(to: CGPoint(x: tabLeading, y: top + tabRadius))
        path.addQuadCurve(
            to: CGPoint(x: tabLeading + tabRadius, y: top),
            control: CGPoint(x: tabLeading, y: top)
        )
        path.addLine(to: CGPoint(x: tabTrailing - tabRadius, y: top))
        path.addQuadCurve(
            to: CGPoint(x: tabTrailing, y: top + tabRadius),
            control: CGPoint(x: tabTrailing, y: top)
        )
        path.addLine(to: CGPoint(x: tabTrailing, y: bottom - trailingRadius))
        path.addQuadCurve(
            to: CGPoint(x: tabTrailing + trailingRadius, y: bottom),
            control: CGPoint(x: tabTrailing, y: bottom)
        )
        path.addLine(to: CGPoint(x: area.maxX - trailingRadius, y: bottom))
        path.addQuadCurve(
            to: CGPoint(x: area.maxX, y: bottom + trailingRadius),
            control: CGPoint(x: area.maxX, y: bottom)
        )
        return path
    }
}

/// Columns of the same width. Its ideal width fits the widest one in every column,
/// so `ViewThatFits` rejects it as soon as one column is too narrow.
nonisolated struct EqualColumns: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else {
            return .zero
        }
        let count = CGFloat(subviews.count)
        let widest = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let width = proposal.width ?? widest * count
        return CGSize(width: width, height: height(of: subviews, columnWidth: width / count))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else {
            return
        }
        let columnWidth = bounds.width / CGFloat(subviews.count)
        for (index, subview) in subviews.enumerated() {
            subview.place(
                at: CGPoint(x: bounds.minX + CGFloat(index) * columnWidth, y: bounds.minY),
                proposal: ProposedViewSize(width: columnWidth, height: bounds.height)
            )
        }
    }

    private func height(of subviews: Subviews, columnWidth: CGFloat) -> CGFloat {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: columnWidth, height: nil)).height }.max() ?? 0
    }
}

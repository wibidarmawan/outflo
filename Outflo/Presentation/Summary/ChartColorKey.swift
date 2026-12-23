//
//  ChartColorKey.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// Names the colors of the daily bars for the month's largest categories; VoiceOver hears the names from the bars instead.
struct ChartColorKey: View {
    // MARK: - Constants

    private static let categoryLimit = 5
    private static let itemSpacing: CGFloat = 12
    private static let lineSpacing: CGFloat = 4
    private static let dotSize: CGFloat = 8
    private static let dotRadius: CGFloat = 2.5
    private static let dotSpacing: CGFloat = 4

    // MARK: - Properties

    /// The month's categories, highest first.
    let categories: [CategoryTotal]
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        WrappingLayout(itemSpacing: Self.itemSpacing, lineSpacing: Self.lineSpacing) {
            ForEach(Array(categories.prefix(Self.categoryLimit).enumerated()), id: \.offset) { _, item in
                HStack(spacing: Self.dotSpacing) {
                    RoundedRectangle(cornerRadius: Self.dotRadius, style: .continuous)
                        .fill(CategoryStyle.color(item.category?.displayColorKey))
                        .frame(width: Self.dotSize, height: Self.dotSize)
                    Text(verbatim: CategoryDisplayName.name(for: item.category, language: language))
                        .font(.caption)
                        .foregroundStyle(Color(.inkSecondary))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }
}

/// Places its subviews in a line and starts a new one when the next subview doesn't fit.
private struct WrappingLayout: Layout {
    let itemSpacing: CGFloat
    let lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrangement(of: subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrangement(of: subviews, width: bounds.width).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    /// Returns each subview's frame and the size around them all.
    private func arrangement(of subviews: Subviews, width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var lineHeight: CGFloat = 0
        var usedWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if origin.x > 0, origin.x + size.width > width {
                origin = CGPoint(x: 0, y: origin.y + lineHeight + lineSpacing)
                lineHeight = 0
            }
            frames.append(CGRect(origin: origin, size: size))
            origin.x += size.width + itemSpacing
            lineHeight = max(lineHeight, size.height)
            usedWidth = max(usedWidth, origin.x - itemSpacing)
        }
        return (frames, CGSize(width: usedWidth, height: origin.y + lineHeight))
    }
}

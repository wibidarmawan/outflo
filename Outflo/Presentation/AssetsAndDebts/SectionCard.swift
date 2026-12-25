//
//  SectionCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

// MARK: - Rules

/// The kind of row that ends a type's card.
nonisolated enum SectionCardEnd: Equatable {
    case items, showAll, settledLabel, settledItems

    /// - Parameters:
    ///   - canFold: true when the list has a "Show All" or "Show Less" row.
    ///   - settledCount: how many items are paid off.
    ///   - showsSettled: true while the paid-off group is open.
    init(canFold: Bool, settledCount: Int, showsSettled: Bool) {
        if settledCount > 0 {
            self = showsSettled ? .settledItems : .settledLabel
        } else {
            self = canFold ? .showAll : .items
        }
    }
}

/// Where a row sits in its card.
nonisolated enum SectionCardPosition {
    case top, middle, bottom

    /// The position of any row but the header.
    init(isLast: Bool) {
        self = isLast ? .bottom : .middle
    }
}

/// The line above a row: none, from the name's edge, or from the content's edge.
enum SectionCardLine {
    case none, name, content
}

/// The measures of a type's card.
enum SectionCardLayout {
    /// Between two cards.
    static let spaceBetween: CGFloat = 16
    /// Above and below every row but the header.
    static let rowInset: CGFloat = 12
    static let headerTopInset: CGFloat = 16
    static let headerBottomInset: CGFloat = 8
    private static let tapSize: CGFloat = 44
    /// The smallest content of a row that is only a button; the row's own insets add the rest of the tap area.
    static let buttonContentHeight = tapSize - 2 * rowInset
}

// MARK: - Row style

extension View {
    /// Draws one row of a type's card; apply it to rows of a plain list without row spacing.
    /// The card is behind the row's content, not a `listRowBackground`: a List changes that only after its rows have moved.
    /// - Parameters:
    ///   - position: decides which corners are round.
    ///   - line: the hairline at the row's top edge.
    ///   - spaceAbove: ground between the card above and this row.
    func sectionCardRow(
        _ position: SectionCardPosition,
        line: SectionCardLine = .none,
        spaceAbove: CGFloat = 0
    ) -> some View {
        let isHeader = position == .top
        return padding(EdgeInsets(
            top: isHeader ? SectionCardLayout.headerTopInset : SectionCardLayout.rowInset,
            leading: CardRowInset.content,
            bottom: isHeader ? SectionCardLayout.headerBottomInset : SectionCardLayout.rowInset,
            trailing: CardRowInset.content
        ))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background {
            SectionCardBackground(position: position, line: line)
        }
        .padding(.horizontal, GroundRowInset.horizontal)
        .padding(.top, spaceAbove)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets())
    }
}

/// One row's part of the card, with the line above the row.
private struct SectionCardBackground: View {
    // MARK: - Properties

    let position: SectionCardPosition
    let line: SectionCardLine
    /// Follows `KindIcon`, so the line starts at the name at every text size.
    @ScaledMetric private var iconScale: CGFloat = 1
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        let topRadius = position == .top ? SurfaceRadius.card : 0
        let bottomRadius = position == .bottom ? SurfaceRadius.card : 0
        UnevenRoundedRectangle(
            topLeadingRadius: topRadius,
            bottomLeadingRadius: bottomRadius,
            bottomTrailingRadius: bottomRadius,
            topTrailingRadius: topRadius,
            style: .continuous
        )
        .fill(Color(.surface))
        // Square at once when a row joins below, so no notch shows; round with the animation when that row leaves.
        .transaction(value: position) { transaction in
            if position != .bottom {
                transaction.animation = nil
            }
        }
        // Reaches one pixel into the row above, or rounded row heights would leave a seam.
        .padding(.top, position == .top ? 0 : -pixel)
        .overlay(alignment: .top) {
            if line != .none {
                Color(.hairline)
                    .frame(height: pixel)
                    .padding(.leading, lineInset)
                    .padding(.trailing, CardRowInset.content)
            }
        }
    }

    // MARK: - Helpers

    private var pixel: CGFloat {
        1 / displayScale
    }

    /// At accessibility sizes the name is under the icon, so its line starts at the content's edge too.
    private var lineInset: CGFloat {
        guard line == .name, !dynamicTypeSize.isAccessibilitySize else {
            return CardRowInset.content
        }
        return CardRowInset.content + AssetCardLayout.iconSize * iconScale + AssetCardLayout.spacing
    }
}

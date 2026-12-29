//
//  DayTotalRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 29/12/26.
//

import SwiftUI

/// The first row of a day's list: the total of the visible transactions over how many there are.
struct DayTotalRow: View {
    // MARK: - Constants

    private static let columnSpacing: CGFloat = 12
    private static let lineSpacing: CGFloat = 2
    private static let hairlineSpacing: CGFloat = 12
    private static let hairlineHeight: CGFloat = 0.5

    // MARK: - Properties

    /// Sum of the visible transactions.
    let total: Decimal
    /// How many transactions the filter leaves.
    let visibleCount: Int
    /// How many transactions the day has.
    let transactionCount: Int
    /// Whether a category is hidden, so the total covers only part of the day.
    let isFiltered: Bool

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: Self.hairlineSpacing) {
            VStack(alignment: .leading, spacing: Self.lineSpacing) {
                HStack(alignment: .firstTextBaseline, spacing: Self.columnSpacing) {
                    Text(isFiltered ? "day.total.filtered" : "day.total")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    RollingAmount(amount: total)
                        // Its full height, or the list row shrinks the text although there is room.
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                }
                .font(.title3.weight(.bold))
                .foregroundStyle(Color(.ink))
                countText
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            Color(.hairline)
                .frame(height: Self.hairlineHeight)
        }
    }

    // MARK: - Subviews

    private var countText: Text {
        isFiltered ? Text("day.count.filtered \(visibleCount) \(transactionCount)") : Text("day.count \(transactionCount)")
    }
}

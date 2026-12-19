//
//  SummaryTotalsRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import SwiftUI

/// The month's income, expenses and net in three columns; stacked when they don't fit or at accessibility sizes.
struct SummaryTotalsRow: View {
    // MARK: - Constants

    private static let columnSpacing: CGFloat = 12
    private static let stackedSpacing: CGFloat = 8
    private static let lineSpacing: CGFloat = 2

    // MARK: - Properties

    /// The summary whose totals are shown.
    let summary: MonthlySummary
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            stacked
        } else {
            ViewThatFits(in: .horizontal) {
                columns
                stacked
            }
        }
    }

    // MARK: - Layouts

    private var columns: some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.columnSpacing) {
            ForEach(Array(figures.enumerated()), id: \.offset) { _, figure in
                figureView(figure)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: Self.stackedSpacing) {
            ForEach(Array(figures.enumerated()), id: \.offset) { _, figure in
                figureView(figure)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Subviews

    /// The amount first, its label below it in footnote gray, never above.
    private func figureView(_ figure: Figure) -> some View {
        VStack(alignment: .leading, spacing: Self.lineSpacing) {
            Text(verbatim: figure.amount)
                .font(.body.weight(.medium))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
            Text(figure.label)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(figure.label))
        .accessibilityValue(Text(verbatim: figure.amount))
    }

    // MARK: - Figures

    private struct Figure {
        let label: LocalizedStringKey
        let amount: String
    }

    private var figures: [Figure] {
        let language = AppLanguage(locale: locale)
        return [
            Figure(label: "summary.income", amount: MoneyFormatter.string(summary.incomeTotal, language: language)),
            Figure(label: "summary.expense", amount: MoneyFormatter.string(summary.expenseTotal, language: language)),
            Figure(label: "summary.net", amount: MoneyFormatter.netString(summary.net, language: language)),
        ]
    }
}

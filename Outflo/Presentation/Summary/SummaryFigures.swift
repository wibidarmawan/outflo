//
//  SummaryFigures.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// The month's expenses, income and net; the first two are buttons that choose the kind shown below.
/// Stacked when they don't fit or at accessibility sizes.
struct SummaryFigures: View {
    // MARK: - Types

    private struct Figure {
        let label: LocalizedStringKey
        let amount: String
        /// The amount VoiceOver reads, with "Rp".
        let spokenAmount: String
    }

    // MARK: - Constants

    private static let minimumColumnGap: CGFloat = 12
    private static let stackedSpacing: CGFloat = 8
    private static let stackedMinimumScale: CGFloat = 0.5
    private static let lineSpacing: CGFloat = 2
    private static let minimumTapHeight: CGFloat = 44

    // MARK: - Properties

    /// The summary whose totals are shown.
    let summary: MonthlySummary
    /// The kind the calendar and panel show.
    let selectedKind: CategoryKind
    /// Called with the kind of the tapped figure.
    let onSelect: @MainActor (CategoryKind) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            kindButton(.expense, isStacked: false)
            Spacer(minLength: Self.minimumColumnGap)
            kindButton(.income, isStacked: false)
            Spacer(minLength: Self.minimumColumnGap)
            netView(isStacked: false)
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: Self.stackedSpacing) {
            kindButton(.expense, isStacked: true)
            kindButton(.income, isStacked: true)
            netView(isStacked: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Subviews

    private func kindButton(_ kind: CategoryKind, isStacked: Bool) -> some View {
        let figure = figure(for: kind)
        let isSelected = kind == selectedKind
        return Button {
            onSelect(kind)
        } label: {
            figureView(
                figure,
                labelColor: isSelected ? selectedColor(for: kind) : Color(.inkSecondary),
                isSelected: isSelected,
                isStacked: isStacked
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(figure.label))
        .accessibilityValue(Text(verbatim: figure.spokenAmount))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func netView(isStacked: Bool) -> some View {
        let figure = netFigure
        return figureView(figure, labelColor: Color(.inkSecondary), isSelected: false, isStacked: isStacked)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(figure.label))
            .accessibilityValue(Text(verbatim: figure.spokenAmount))
    }

    /// The amount first, its label below it, never above.
    /// In columns the amount keeps its full width, which tells `ViewThatFits` when to stack; stacked, a huge one shrinks.
    private func figureView(_ figure: Figure, labelColor: Color, isSelected: Bool, isStacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: Self.lineSpacing) {
            Text(verbatim: figure.amount)
                .font(.title3.bold())
                .monospacedDigit()
                .foregroundStyle(Color(.ink))
                .lineLimit(1)
                .minimumScaleFactor(Self.stackedMinimumScale)
                .fixedSize(horizontal: !isStacked, vertical: true)
                .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
            Text(figure.label)
                .font(.subheadline)
                .fontWeight(isSelected ? .bold : .regular)
                .foregroundStyle(labelColor)
        }
        .frame(minHeight: Self.minimumTapHeight, alignment: .leading)
    }

    // MARK: - Figures

    private func figure(for kind: CategoryKind) -> Figure {
        let language = AppLanguage(locale: locale)
        let total = kind == .expense ? summary.expenseTotal : summary.incomeTotal
        return Figure(
            label: kind == .expense ? "summary.expense" : "summary.income",
            amount: MoneyFormatter.plain(total, language: language),
            spokenAmount: MoneyFormatter.string(total, language: language)
        )
    }

    private var netFigure: Figure {
        let language = AppLanguage(locale: locale)
        return Figure(
            label: "summary.net",
            amount: MoneyFormatter.plainNet(summary.net, language: language),
            spokenAmount: MoneyFormatter.netString(summary.net, language: language)
        )
    }

    /// Blue is the app's own color, green means money in.
    private func selectedColor(for kind: CategoryKind) -> Color {
        switch kind {
        case .expense: .accentColor
        case .income: Color(.incomeText)
        }
    }
}

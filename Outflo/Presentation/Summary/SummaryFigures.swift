//
//  SummaryFigures.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// The month's expenses and income as two tabs that choose the kind shown below; one line joins the chosen tab
/// to the calendar and the panel. As wide as the screen.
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

    private static let screenMargin: CGFloat = 20
    /// Between an amount and the end of its tab.
    private static let trailingInset: CGFloat = 12
    private static let verticalInset: CGFloat = 12
    private static let minimumTabHeight: CGFloat = 72
    private static let stackedSpacing: CGFloat = 8
    private static let stackedInset: CGFloat = 16
    private static let stackedMinimumScale: CGFloat = 0.5
    private static let lineSpacing: CGFloat = 2
    /// The amount that isn't chosen, next to the chosen one. Shrinking it keeps room for the larger size in both tabs.
    private static let unselectedScale: CGFloat = 1 / 1.2

    // MARK: - Properties

    /// The summary whose totals are shown.
    let summary: MonthlySummary
    /// The kind the calendar and panel show.
    let selectedKind: CategoryKind
    /// Called with the kind of the tapped figure.
    let onSelect: @MainActor (CategoryKind) -> Void
    @ScaledMetric(relativeTo: .title3) private var amountSize: CGFloat = 24
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    tabs
                    stacked
                }
            }
        }
        .animation(SummaryMotion.tabSlide(reduceMotion: reduceMotion), value: selectedKind)
    }

    // MARK: - Layouts

    private var tabs: some View {
        EqualColumns {
            tab(.expense)
            tab(.income)
        }
        .background {
            ZStack {
                KindTabOutline(position: selectedKind == .expense ? 0 : 1)
                    .stroke(tint(for: selectedKind), lineWidth: KindTabOutline.lineWidth)
                    // Under Reduce Motion a new outline fades in, instead of one sliding across.
                    .id(reduceMotion ? selectedKind : nil)
                    .transition(.opacity)
            }
            .accessibilityHidden(true)
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: Self.stackedSpacing) {
            stackedRow(.expense)
            stackedRow(.income)
        }
        .padding(.horizontal, Self.screenMargin)
    }

    // MARK: - Subviews

    private func tab(_ kind: CategoryKind) -> some View {
        kindButton(kind) {
            figureView(kind, isStacked: false)
                .padding(.leading, Self.screenMargin)
                .padding(.trailing, Self.trailingInset)
                .padding(.vertical, Self.verticalInset)
                .frame(maxWidth: .infinity, minHeight: Self.minimumTabHeight, alignment: .leading)
        }
    }

    /// The chosen row has an outline of its own, since there is no tab to join.
    private func stackedRow(_ kind: CategoryKind) -> some View {
        kindButton(kind) {
            figureView(kind, isStacked: true)
                .padding(.horizontal, Self.stackedInset)
                .padding(.vertical, Self.verticalInset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay {
                    RoundedRectangle(cornerRadius: SurfaceRadius.card, style: .continuous)
                        .strokeBorder(tint(for: kind), lineWidth: KindTabOutline.lineWidth)
                        .opacity(kind == selectedKind ? 1 : 0)
                }
        }
    }

    private func kindButton(_ kind: CategoryKind, @ViewBuilder label: () -> some View) -> some View {
        let figure = figure(for: kind)
        return Button {
            onSelect(kind)
        } label: {
            label()
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(figure.label))
        .accessibilityValue(Text(verbatim: figure.spokenAmount))
        .accessibilityAddTraits(kind == selectedKind ? .isSelected : [])
    }

    /// The amount first, its label below it, never above.
    /// In tabs the amount keeps its full width, which tells `ViewThatFits` when to stack; stacked, a huge one shrinks.
    private func figureView(_ kind: CategoryKind, isStacked: Bool) -> some View {
        let figure = figure(for: kind)
        let isSelected = kind == selectedKind
        return VStack(alignment: .leading, spacing: Self.lineSpacing) {
            // Two views, so hiding fades instead of rolling the digits.
            ZStack(alignment: .leading) {
                if hidesAmounts {
                    Text(verbatim: figure.amount)
                        .transition(.opacity)
                } else {
                    Text(verbatim: figure.amount)
                        .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
                        .transition(.opacity)
                }
            }
            .font(.system(size: amountSize, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(isSelected ? Color(.ink) : Color(.inkSecondary))
            .lineLimit(1)
            .minimumScaleFactor(Self.stackedMinimumScale)
            .fixedSize(horizontal: !isStacked, vertical: true)
            .animation(reduceMotion ? nil : SummaryMotion.tabSlide(reduceMotion: false)) { content in
                content.scaleEffect(isSelected ? 1 : Self.unselectedScale, anchor: .bottomLeading)
            }
            Text(figure.label)
                .font(.subheadline)
                .fontWeight(isSelected ? .bold : .regular)
                .foregroundStyle(isSelected ? tint(for: kind) : Color(.inkSecondary))
        }
    }

    // MARK: - Figures

    private func figure(for kind: CategoryKind) -> Figure {
        let language = AppLanguage(locale: locale)
        let mask = AmountMask(isHidden: hidesAmounts, language: language)
        let total = kind == .expense ? summary.expenseTotal : summary.incomeTotal
        return Figure(
            label: kind == .expense ? "summary.expense" : "summary.income",
            amount: mask.shown(MoneyFormatter.plain(total, language: language)),
            spokenAmount: mask.spoken(MoneyFormatter.string(total, language: language))
        )
    }

    /// Blue is the app's own color, green means money in.
    private func tint(for kind: CategoryKind) -> Color {
        switch kind {
        case .expense: .accentColor
        case .income: Color(.incomeText)
        }
    }
}

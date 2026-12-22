//
//  SummaryPanel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// The panel under the calendar: the Categories | Daily control and the chosen view of the month.
/// It is as wide as the screen and its color continues to the bottom, behind the bars.
struct SummaryPanel: View {
    // MARK: - Constants

    private static let screenMargin: CGFloat = 20
    private static let verticalInset: CGFloat = 16
    private static let sectionSpacing: CGFloat = 16
    private static let donutSize: CGFloat = 160
    private static let donutSpacing: CGFloat = 18
    private static let barsHeight: CGFloat = 140
    private static let rowInset: CGFloat = 8
    /// How far the panel's color runs past its content, enough to cover the bars and an overscroll.
    private static let bottomOverflow: CGFloat = 1_000
    private static let modeTransitionScale: CGFloat = 0.92
    /// The charts have a fixed height, so their text stops growing here; everything else keeps every size.
    private static let chartMaximumTypeSize = DynamicTypeSize.xxxLarge

    // MARK: - Properties

    /// The month's numbers for the kind shown.
    let summary: MonthlySummary
    @Binding var mode: SummaryChartMode
    /// Called with the category of a tapped slice or row.
    let onSelectCategory: @MainActor (CategoryTotal) -> Void
    /// Called with the start of the day of a tapped bar or income row.
    let onSelectDay: @MainActor (Date) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        VStack(spacing: Self.sectionSpacing) {
            modePicker
            ZStack(alignment: .top) {
                kindContent
                    .id(summary.kind)
                    .transition(modeTransition)
            }
        }
        .padding(.horizontal, Self.screenMargin)
        .padding(.vertical, Self.verticalInset)
        .frame(maxWidth: .infinity)
        .background {
            UnevenRoundedRectangle(
                topLeadingRadius: SurfaceRadius.panel,
                topTrailingRadius: SurfaceRadius.panel,
                style: .continuous
            )
            .fill(Color(.surface))
            .padding(.bottom, -Self.bottomOverflow)
        }
    }

    // MARK: - Subviews

    private var modePicker: some View {
        Picker("summary.chartMode", selection: $mode) {
            Text("summary.mode.categories").tag(SummaryChartMode.categories)
            Text("summary.mode.daily").tag(SummaryChartMode.daily)
        }
        .pickerStyle(.segmented)
        .controlSize(.large)
        .labelsHidden()
    }

    /// One kind's content or empty line; a new kind replaces it whole, so the two kinds' charts never morph into each other.
    @ViewBuilder
    private var kindContent: some View {
        if summary.total == 0 {
            SummaryEmptyLine(kind: summary.kind, month: summary.monthStart)
                .padding(.vertical, Self.verticalInset)
        } else {
            switch mode {
            case .categories:
                categoriesContent
                    .transition(modeTransition)
            case .daily:
                dailyContent
                    .transition(modeTransition)
            }
        }
    }

    /// The donut with the top categories beside it and the rest below; at accessibility sizes the whole list is below.
    private var categoriesContent: some View {
        let split = CategorySplit(summary.categories)
        let isStacked = dynamicTypeSize.isAccessibilitySize
        return VStack(spacing: Self.sectionSpacing) {
            if isStacked {
                donut
            } else {
                HStack(spacing: Self.donutSpacing) {
                    donut
                    CategoryLegend(categories: split.beside, onSelect: onSelectCategory)
                }
            }
            categoryRows(isStacked ? summary.categories : split.below)
        }
    }

    private var donut: some View {
        CategoryDonutChart(summary: summary, onSelect: onSelectCategory)
            .frame(width: Self.donutSize, height: Self.donutSize)
            .dynamicTypeSize(...Self.chartMaximumTypeSize)
    }

    private var dailyContent: some View {
        VStack(spacing: Self.sectionSpacing) {
            DailyFigures(summary: summary)
            switch summary.kind {
            case .expense:
                DailyBarsChart(summary: summary, onSelect: onSelectDay)
                    .frame(height: Self.barsHeight)
                    .dynamicTypeSize(...Self.chartMaximumTypeSize)
                ChartColorKey(categories: summary.categories)
            case .income:
                IncomeDayList(rows: IncomeDayRow.rows(from: summary), onSelect: onSelectDay)
            }
            categoryRows(summary.categories)
        }
    }

    @ViewBuilder
    private func categoryRows(_ categories: [CategoryTotal]) -> some View {
        if !categories.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(categories.enumerated()), id: \.offset) { _, item in
                    Button {
                        onSelectCategory(item)
                    } label: {
                        CategoryTotalRow(item: item)
                            .padding(.vertical, Self.rowInset)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Transition

    /// Scale and fade between the two views; a plain crossfade under Reduce Motion.
    private var modeTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: Self.modeTransitionScale))
    }
}

/// "No spending in December", for a month without anything of `kind`.
struct SummaryEmptyLine: View {
    let kind: CategoryKind
    /// Any moment of the month shown.
    let month: Date
    @Environment(\.locale) private var locale

    var body: some View {
        Text(textKey)
            .foregroundStyle(Color(.inkSecondary))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    private var textKey: LocalizedStringKey {
        let monthName = month.formatted(.dateTime.month(.wide).locale(locale))
        switch kind {
        case .expense: return "summary.empty \(monthName)"
        case .income: return "summary.empty.income \(monthName)"
        }
    }
}

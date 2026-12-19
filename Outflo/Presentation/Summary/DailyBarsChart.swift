//
//  DailyBarsChart.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Charts
import Domain
import SwiftUI

/// The Daily chart: the month total and "avg · peak" above one bar per day, stacked by category color.
struct DailyBarsChart: View {
    // MARK: - Types

    /// One category's slice of one day's bar.
    private struct Segment: Identifiable {
        let id: String
        let day: Date
        let category: Domain.Category?
        let amount: Decimal
    }

    // MARK: - Constants

    /// Day numbers always labeled on the axis, besides today and the last day.
    private static let fixedAxisDays = [1, 7, 14]
    /// A fixed label this close to today (in days) is dropped so the two don't overlap.
    private static let axisLabelClearance = 2
    /// Bars span a whole day, so labels sit at noon to line up with the bar's center.
    private static let halfDay: TimeInterval = 12 * 60 * 60
    private static let barCornerRadius: CGFloat = 1.5
    private static let headerMinimumScale: CGFloat = 0.6

    // MARK: - Properties

    /// The month's numbers; `days` covers every day of the month.
    let summary: MonthlySummary
    /// Called with the start of the tapped day, only for days with spending.
    let onSelect: @MainActor (Date) -> Void
    @State private var selectedDay: Date?
    /// Room under the plot for the day labels; grows with Dynamic Type.
    @ScaledMetric private var axisLabelHeight: CGFloat = 18
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        VStack(alignment: .leading, spacing: 2) {
            header(language: language)
            chart(language: language)
        }
    }

    // MARK: - Subviews

    private func header(language: AppLanguage) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(MoneyFormatter.string(summary.total, language: language))
                .font(.title.bold())
            Text("summary.daily.stats \(MoneyFormatter.wholeString(summary.averagePerDay, language: language)) \(peakText(language: language))")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(Self.headerMinimumScale)
        .accessibilityElement(children: .combine)
    }

    private func chart(language: AppLanguage) -> some View {
        Chart {
            ForEach(segments) { segment in
                BarMark(
                    x: .value("Day", segment.day, unit: .day),
                    y: .value("Amount", segment.amount.chartValue)
                )
                .foregroundStyle(CategoryStyle.color(segment.category?.colorKey))
                .cornerRadius(Self.barCornerRadius)
            }
            RuleMark(y: .value("Zero", 0))
                .foregroundStyle(.separator)
        }
        .chartXScale(domain: monthDomain)
        .chartYAxis(.hidden)
        .chartXAxis(.hidden)
        .chartOverlay { proxy in
            axisLabels(proxy: proxy)
        }
        .padding(.bottom, axisLabelHeight)
        .chartXSelection(value: $selectedDay)
        .chartGesture { proxy in
            SpatialTapGesture().onEnded { tap in
                proxy.selectXValue(at: tap.location.x)
            }
        }
        .accessibilityLabel(Text(chartLabelKey))
        .accessibilityChildren {
            // One VoiceOver element per day with spending, laid out in day columns so each sits on its bar;
            // activating it opens that day's list like a tap does.
            HStack(spacing: 0) {
                ForEach(summary.days, id: \.date) { day in
                    if !day.isFuture && day.total > 0 {
                        Rectangle()
                            .accessibilityLabel(day.date.formatted(.dateTime.day().month(.wide).locale(locale)))
                            .accessibilityValue(accessibilityValue(for: day, language: language))
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { onSelect(day.date) }
                    } else {
                        Color.clear
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .onChange(of: selectedDay) { _, day in
            guard let day else {
                return
            }
            selectedDay = nil
            // The bar holding `day`, found without a calendar so it always matches the summary's own days.
            guard let tapped = summary.days.last(where: { $0.date <= day }), tapped.total > 0 else {
                return
            }
            onSelect(tapped.date)
        }
    }

    /// Day labels drawn under the plot at each bar's center; the built-in axis placed them off-center and dropped the last day.
    private func axisLabels(proxy: ChartProxy) -> some View {
        GeometryReader { geometry in
            if let plotFrame = proxy.plotFrame {
                let frame = geometry[plotFrame]
                ForEach(axisDays, id: \.self) { day in
                    if let x = proxy.position(forX: day) {
                        axisLabel(for: day)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize()
                            .position(x: frame.minX + x, y: frame.maxY + axisLabelHeight / 2)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func axisLabel(for day: Date) -> some View {
        if calendar.isDateInToday(day) {
            Text("summary.today")
        } else {
            Text(day, format: .dateTime.day())
        }
    }

    // MARK: - Data

    /// Every category slice of every past day with spending.
    private var segments: [Segment] {
        spendingDays.flatMap { day in
            parts(of: day).map { part in
                Segment(
                    id: "\(day.date.timeIntervalSinceReferenceDate)-\(part.category?.id.uuidString ?? "none")",
                    day: day.date,
                    category: part.category,
                    amount: part.amount
                )
            }
        }
    }

    /// A day's spending per category, in the Summary list's order so colors stack the same way each day.
    private func parts(of day: DailyTotal) -> [(category: Domain.Category?, amount: Decimal)] {
        let order = summary.categories.map { $0.category?.id }
        let categoriesByID = Dictionary(
            summary.categories.compactMap { item in item.category.map { ($0.id, $0) } },
            uniquingKeysWith: { first, _ in first }
        )
        return day.byCategory
            .filter { $0.value > 0 }
            .sorted { (order.firstIndex(of: $0.key) ?? order.count) < (order.firstIndex(of: $1.key) ?? order.count) }
            .map { categoryID, amount in (categoryID.flatMap { categoriesByID[$0] }, amount) }
    }

    /// Past days with spending, in date order.
    private var spendingDays: [DailyTotal] {
        summary.days.filter { !$0.isFuture && $0.total > 0 }
    }

    /// From the first day of the month to the end of its last day, so future days keep their empty slots.
    private var monthDomain: ClosedRange<Date> {
        let start = summary.days.first?.date ?? summary.monthStart
        let lastDay = summary.days.last?.date ?? start
        let end = calendar.date(byAdding: .day, value: 1, to: lastDay) ?? lastDay
        return start...end
    }

    /// Days 1, 7 and 14, today and the last day, each placed under its bar's center; a day too close to today is dropped.
    private var axisDays: [Date] {
        var labeled = Self.fixedAxisDays.compactMap { number in
            summary.days.first { dayNumber($0.date) == number }?.date
        }
        if let lastDay = summary.days.last?.date {
            labeled.append(lastDay)
        }
        if let today = summary.days.first(where: { calendar.isDateInToday($0.date) })?.date {
            labeled = labeled.filter { abs(dayNumber($0) - dayNumber(today)) > Self.axisLabelClearance } + [today]
        }
        return labeled.sorted().map { $0.addingTimeInterval(Self.halfDay) }
    }

    private func dayNumber(_ date: Date) -> Int {
        calendar.component(.day, from: date)
    }

    // MARK: - Text

    /// What VoiceOver calls the chart, for the kind shown.
    private var chartLabelKey: LocalizedStringKey {
        switch summary.kind {
        case .expense: "summary.chart.daily"
        case .income: "summary.chart.daily.income"
        }
    }

    private func peakText(language: AppLanguage) -> String {
        MoneyFormatter.string(summary.peakDay?.total ?? 0, language: language)
    }

    /// The day's total, then each category's part in the Summary list's order.
    private func accessibilityValue(for day: DailyTotal, language: AppLanguage) -> String {
        let categoryParts = parts(of: day).map { part in
            "\(CategoryDisplayName.name(for: part.category, language: language)) \(MoneyFormatter.string(part.amount, language: language))"
        }
        return ([MoneyFormatter.string(day.total, language: language)] + categoryParts).joined(separator: ", ")
    }
}

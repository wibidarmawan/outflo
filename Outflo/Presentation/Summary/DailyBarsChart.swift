//
//  DailyBarsChart.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Charts
import Domain
import SwiftUI

/// The Daily chart of expenses: one bar per day, stacked by category color, with a dashed line at the average per day.
struct DailyBarsChart: View {
    // MARK: - Types

    /// One category's slice of one day's bar.
    private struct Segment: Identifiable {
        let id: String
        let day: Date
        let part: DayCategoryPart
        /// How much of its height the day's bar has now, from 0 to 1.
        let growth: Double
    }

    // MARK: - Constants

    /// Day numbers always labeled on the axis, besides today and the last day.
    private static let fixedAxisDays = [1, 7, 14]
    /// A fixed label this close to today (in days) is dropped so the two don't overlap.
    private static let axisLabelClearance = 2
    /// Bars span a whole day, so labels sit at noon to line up with the bar's center.
    private static let halfDay: TimeInterval = 12 * 60 * 60
    private static let barCornerRadius: CGFloat = 1.5
    private static let averageLineStyle = StrokeStyle(lineWidth: 1.5, dash: [3, 3])

    // MARK: - Properties

    /// The month's numbers; `days` covers every day of the month.
    let summary: MonthlySummary
    /// Called with the start of the tapped day, only for days with spending.
    let onSelect: @MainActor (Date) -> Void
    @State private var selectedDay: Date?
    /// Room under the plot for the day labels; grows with Dynamic Type.
    @ScaledMetric private var axisLabelHeight: CGFloat = 18
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts
    @Environment(\.calendar) private var calendar
    @Environment(\.chartProgress) private var progress

    // MARK: - Body

    var body: some View {
        chart(language: AppLanguage(locale: locale))
    }

    // MARK: - Subviews

    private func chart(language: AppLanguage) -> some View {
        Chart {
            ForEach(segments) { segment in
                BarMark(
                    x: .value("Day", segment.day, unit: .day),
                    y: .value("Amount", segment.part.amount.chartValue * segment.growth)
                )
                .foregroundStyle(CategoryStyle.color(segment.part.category?.displayColorKey))
                .cornerRadius(Self.barCornerRadius)
            }
            RuleMark(y: .value("Zero", 0))
                .foregroundStyle(Color(.hairline))
            RuleMark(y: .value("Average", summary.averagePerDay.chartValue))
                .foregroundStyle(Color(.ink))
                .lineStyle(Self.averageLineStyle)
        }
        .chartXScale(domain: monthDomain)
        .chartYScale(domain: 0...highestValue)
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
        .accessibilityLabel("summary.chart.daily")
        .accessibilityChildren {
            // One VoiceOver element per day with spending, laid out in day columns so each sits on its bar;
            // activating it opens that day's list like a tap does.
            HStack(spacing: 0) {
                ForEach(summary.days, id: \.date) { day in
                    if isSpendingDay(day) {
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
                            .foregroundStyle(Color(.inkSecondary))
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
        summary.days.enumerated().filter { isSpendingDay($0.element) }.flatMap { index, day in
            let growth = SummaryMotion.barGrowth(dayIndex: index, dayCount: summary.days.count, progress: progress)
            return summary.categoryParts(of: day).map { part in
                Segment(id: "\(day.date.timeIntervalSinceReferenceDate)-\(part.id)", day: day.date, part: part, growth: growth)
            }
        }
    }

    /// True for a past day with spending; only these have a bar.
    private func isSpendingDay(_ day: DailyTotal) -> Bool {
        !day.isFuture && day.total > 0
    }

    /// The top of the chart: the highest bar, or the average when future transactions lift it above every bar.
    private var highestValue: Double {
        max(summary.days.filter(isSpendingDay).map(\.total).max() ?? 0, summary.averagePerDay).chartValue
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

    /// Hides the amounts while the owner wants that.
    private var mask: AmountMask {
        AmountMask(isHidden: hidesAmounts, language: AppLanguage(locale: locale))
    }

    /// The day's total, then each category's part in the Summary list's order; only the names while amounts are hidden.
    private func accessibilityValue(for day: DailyTotal, language: AppLanguage) -> String {
        let categoryParts = summary.categoryParts(of: day).map { part in
            let name = CategoryDisplayName.name(for: part.category, language: language)
            return mask.isHidden ? name : "\(name) \(MoneyFormatter.string(part.amount, language: language))"
        }
        return ([mask.spoken(MoneyFormatter.string(day.total, language: language))] + categoryParts).joined(separator: ", ")
    }
}

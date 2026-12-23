//
//  SpendingCalendar.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// The month as seven columns of days, each colored by how its total compares with the average per day.
/// Its height is the same every month. The caller caps the text size, because the cells scale with it.
struct SpendingCalendar: View {
    // MARK: - Constants

    private static let headerSpacing: CGFloat = 6
    private static let cellTextSpacing: CGFloat = 1
    private static let cellTextInset: CGFloat = 2
    private static let amountMinimumScale: CGFloat = 0.6
    private static let weekdayMinimumScale: CGFloat = 0.7
    /// A sliding month travels this much further than its own width, so it also crosses the screen's margin.
    private static let slideMargin: CGFloat = 20

    // MARK: - Properties

    /// The month's numbers; `days` covers every day of the month.
    let summary: MonthlySummary
    /// The direction of the owner's last month step.
    let monthStep: MonthStep
    /// Where each day is registered as the source of its list's zoom.
    let zoomNamespace: Namespace.ID
    /// Called with the start of the tapped day, only for days with a total.
    let onSelect: @MainActor (Date) -> Void
    @ScaledMetric(relativeTo: .caption) private var textScale: CGFloat = 1
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        VStack(spacing: Self.headerSpacing) {
            weekdayHeader
            slidingGrid
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(calendarLabelKey))
    }

    // MARK: - Subviews

    private var weekdayHeader: some View {
        HStack(spacing: MonthGrid.cellGap) {
            ForEach(Array(MonthGrid.weekdaySymbols(calendar: calendar, locale: locale).enumerated()), id: \.offset) { _, symbol in
                Text(verbatim: symbol)
                    .font(.caption)
                    .foregroundStyle(Color(.inkSecondary))
                    .lineLimit(1)
                    .minimumScaleFactor(Self.weekdayMinimumScale)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    /// Replaces the whole grid when the month changes; the reader only gives the slide its width.
    private var slidingGrid: some View {
        GeometryReader { geometry in
            ZStack(alignment: .top) {
                dayGrid
                    .id(summary.monthStart)
                    .transition(MonthSlide(
                        step: monthStep,
                        distance: geometry.size.width + Self.slideMargin,
                        reduceMotion: reduceMotion
                    ))
            }
        }
        .frame(height: MonthGrid.height(cellScale: cellScale))
    }

    private var dayGrid: some View {
        let grid = MonthGrid(days: summary.days, calendar: calendar)
        return VStack(spacing: 0) {
            ForEach(0..<grid.rowCount, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<MonthGrid.columnCount, id: \.self) { column in
                        cell(row: row, column: column, in: grid)
                            .frame(maxWidth: .infinity)
                            .frame(height: grid.cellHeight * cellScale + MonthGrid.cellGap)
                            .animation(
                                SummaryMotion.kindSweep(
                                    row: row,
                                    column: column,
                                    kind: summary.kind,
                                    reduceMotion: reduceMotion
                                ),
                                value: summary.kind
                            )
                    }
                }
            }
        }
        // Each cell carries half a gap on every side as tap area; the outer halves don't count as layout.
        .padding(-MonthGrid.cellGap / 2)
    }

    @ViewBuilder
    private func cell(row: Int, column: Int, in grid: MonthGrid) -> some View {
        let index = row * MonthGrid.columnCount + column - grid.leadingBlankCount
        if summary.days.indices.contains(index) {
            dayCell(summary.days[index])
        } else {
            Color.clear
                .accessibilityHidden(true)
        }
    }

    /// A button for a day with a total; other days are disabled and VoiceOver skips them.
    /// Always the same view, so its color can animate when the kind switches.
    private func dayCell(_ day: DailyTotal) -> some View {
        let style = CalendarDayStyle(day: day, average: summary.averagePerDay, kind: summary.kind)
        let hasTotal = day.total > 0
        return Button {
            onSelect(day.date)
        } label: {
            // Every day is a source, even one without a total: its last transaction can be deleted while its list is open.
            dayLabel(day, style: style)
                .matchedTransitionSource(id: day.date, in: zoomNamespace) { source in
                    source.clipShape(.rect(cornerRadius: SurfaceRadius.calendarCell, style: .continuous))
                }
                .padding(MonthGrid.cellGap / 2)
                .contentShape(.rect)
        }
        .buttonStyle(CalendarCellButtonStyle())
        .disabled(!hasTotal)
        .accessibilityLabel(Text(day.date, format: .dateTime.day().month(.wide)))
        .accessibilityValue(Text(verbatim: mask.spoken(MoneyFormatter.string(day.total, language: language))))
        .accessibilityHidden(!hasTotal)
    }

    private func dayLabel(_ day: DailyTotal, style: CalendarDayStyle) -> some View {
        let isToday = calendar.isDateInToday(day.date)
        return VStack(spacing: Self.cellTextSpacing) {
            Text(day.date, format: .dateTime.day())
                .font(.caption2)
                .fontWeight(isToday ? .bold : .regular)
                .foregroundStyle(dateColor(style, isToday: isToday))
            if let amount = amountText(day, style: style) {
                Text(verbatim: amount)
                    .font(.caption.bold())
                    .foregroundStyle(textColor(style))
                    .minimumScaleFactor(Self.amountMinimumScale)
                    .contentTransition(.opacity)
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .padding(.horizontal, Self.cellTextInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(backgroundColor(style), in: .rect(cornerRadius: SurfaceRadius.calendarCell, style: .continuous))
    }

    // MARK: - Style

    /// Cells grow with the text, but never get shorter: caption text stops shrinking at the default size.
    private var cellScale: CGFloat {
        max(textScale, 1)
    }

    /// The compact amount; days without one show only their date.
    private func amountText(_ day: DailyTotal, style: CalendarDayStyle) -> String? {
        switch style {
        case .filled, .zero: mask.cell(MoneyFormatter.compactCell(day.total, language: language))
        case .blank, .future: nil
        }
    }

    private func backgroundColor(_ style: CalendarDayStyle) -> Color {
        switch style {
        case .filled(let level): HeatPalette.background(level, kind: summary.kind)
        case .zero, .blank: Color(.surface)
        case .future: .clear
        }
    }

    private func textColor(_ style: CalendarDayStyle) -> Color {
        switch style {
        case .filled(let level): HeatPalette.text(level, kind: summary.kind)
        case .zero, .blank, .future: Color(.inkSecondary)
        }
    }

    /// Today's date stands out on an uncolored day too.
    private func dateColor(_ style: CalendarDayStyle, isToday: Bool) -> Color {
        if case .filled = style {
            return textColor(style)
        }
        return isToday ? Color(.ink) : textColor(style)
    }

    // MARK: - Text

    /// Hides the amounts while the owner wants that.
    private var mask: AmountMask {
        AmountMask(isHidden: hidesAmounts, language: AppLanguage(locale: locale))
    }

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }

    /// What VoiceOver calls the calendar, for the kind shown.
    private var calendarLabelKey: LocalizedStringKey {
        switch summary.kind {
        case .expense: "summary.calendar.expense"
        case .income: "summary.calendar.income"
        }
    }
}

/// Dims a pressed day; unlike the plain style it leaves disabled days at full strength.
private struct CalendarCellButtonStyle: ButtonStyle {
    private static let pressedOpacity = 0.6

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? Self.pressedOpacity : 1)
    }
}

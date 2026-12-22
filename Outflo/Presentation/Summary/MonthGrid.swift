//
//  MonthGrid.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation

/// Where a month's days sit in the seven-column calendar.
struct MonthGrid: Equatable {
    // MARK: - Constants

    static let columnCount = 7
    /// The space between two cells.
    static let cellGap: CGFloat = 5
    private static let regularRowCount = 5
    private static let tallRowCount = 6
    private static let regularCellHeight: CGFloat = 42
    /// Six rows of these are as high as five regular ones, so the panel below never moves.
    private static let compactCellHeight: CGFloat = 34

    // MARK: - Properties

    /// Empty cells before day 1.
    let leadingBlankCount: Int
    let rowCount: Int
    /// The height of one cell at the default text size.
    let cellHeight: CGFloat

    /// Lays out a month.
    /// - Parameters:
    ///   - days: every day of the month, in date order.
    ///   - calendar: decides the weekday of day 1 and the first day of the week.
    init(days: [DailyTotal], calendar: Calendar) {
        leadingBlankCount = days.first.map { day in
            let weekday = calendar.component(.weekday, from: day.date)
            return (weekday - calendar.firstWeekday + Self.columnCount) % Self.columnCount
        } ?? 0
        let cellCount = leadingBlankCount + days.count
        rowCount = (cellCount + Self.columnCount - 1) / Self.columnCount
        cellHeight = rowCount >= Self.tallRowCount ? Self.compactCellHeight : Self.regularCellHeight
    }

    /// Returns the calendar's height, the same for every month; a four-row month leaves its last row empty.
    static func height(cellScale: CGFloat) -> CGFloat {
        CGFloat(regularRowCount) * regularCellHeight * cellScale + CGFloat(regularRowCount - 1) * cellGap
    }

    /// Returns the short weekday names in `locale`, starting with the calendar's first weekday.
    static func weekdaySymbols(calendar: Calendar, locale: Locale) -> [String] {
        var localized = calendar
        localized.locale = locale
        let symbols = localized.shortStandaloneWeekdaySymbols
        // From `calendar`: a new locale can bring its own first weekday, but the iPhone's setting decides.
        let firstIndex = calendar.firstWeekday - 1
        return Array(symbols[firstIndex...] + symbols[..<firstIndex])
    }
}

/// How one day looks in the calendar.
enum CalendarDayStyle: Equatable {
    /// A day with a total, future days included.
    case filled(HeatLevel)
    /// An expense day that shows "0".
    case zero
    /// An income day that shows only its date.
    case blank
    /// A day after today without a total: the date alone, with no background.
    case future

    /// Creates the style of `day`.
    /// - Parameters:
    ///   - average: the month's average per day for `kind`.
    ///   - kind: the kind the calendar shows.
    init(day: DailyTotal, average: Decimal, kind: CategoryKind) {
        if let level = HeatLevel(total: day.total, average: average) {
            self = .filled(level)
        } else if day.isFuture {
            self = .future
        } else {
            self = kind == .expense ? .zero : .blank
        }
    }
}

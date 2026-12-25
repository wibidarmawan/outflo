//
//  DueDateText.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation

/// A day someone has to pay, as text: the date, and how far away it is.
enum DueDateText {
    // MARK: - Constants

    /// Between the date and what follows it.
    static let separator = " · "
    /// Further away than this, the date alone says enough.
    private static let furthestCountedDay = 30
    private static let todayKey = "debt.due.today"
    private static let tomorrowKey = "debt.due.tomorrow"
    private static let inDaysKey = "debt.due.inDays %lld"

    // MARK: - Text

    /// Returns a due date such as "Jan 5, 2027" or "5 Jan 2027".
    static func date(_ date: Date, calendar: Calendar, language: AppLanguage) -> String {
        date.formatted(
            Date.FormatStyle(locale: language.locale, calendar: calendar, timeZone: calendar.timeZone)
                .day()
                .month(.abbreviated)
                .year()
        )
    }

    /// Returns "Jan 5, 2027 · in 12 days"; a date that has passed or is far away stands alone.
    static func detail(for dueDate: Date, today: Date, calendar: Calendar, language: AppLanguage) -> String {
        let days = CalendarDay.days(from: today, to: dueDate, calendar: calendar)
        return [date(dueDate, calendar: calendar, language: language), relativeDay(days, language: language)]
            .compactMap(\.self)
            .joined(separator: separator)
    }

    // MARK: - Helpers

    /// "Today", "Tomorrow" or "in 12 days"; nil for a day that has passed or is too far away.
    private static func relativeDay(_ days: Int, language: AppLanguage) -> String? {
        switch days {
        case 0: Localizer.string(todayKey, language: language)
        case 1: Localizer.string(tomorrowKey, language: language)
        case 2...furthestCountedDay: String(format: Localizer.string(inDaysKey, language: language), days)
        default: nil
        }
    }
}

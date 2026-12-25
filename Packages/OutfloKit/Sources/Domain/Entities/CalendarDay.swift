//
//  CalendarDay.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Dates that stand for a whole day.
public enum CalendarDay {
    /// Far enough from midnight that the day is the same in every Indonesian time zone.
    private static let storedHour = 12

    /// Returns 12:00 on the calendar day of `day`.
    static func noon(on day: Date, calendar: Calendar) -> Date {
        calendar.date(bySettingHour: storedHour, minute: 0, second: 0, of: day) ?? day
    }

    /// Calendar days from `start` to `end`; negative when `end` is earlier.
    public static func days(from start: Date, to end: Date, calendar: Calendar) -> Int {
        let startDay = calendar.startOfDay(for: start)
        let endDay = calendar.startOfDay(for: end)
        return calendar.dateComponents([.day], from: startDay, to: endDay).day ?? 0
    }
}

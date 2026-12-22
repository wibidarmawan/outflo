//
//  ReceiptDateReader.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Finds when a receipt was printed. Numeric dates are read day first, as in Indonesia.
struct ReceiptDateReader {
    // MARK: - Constants

    /// Day, month and year with one repeated separator, which may be doubled or have spaces around it.
    private static let dayFirstPattern =
        #"(?<![0-9])(?<![0-9][/.-])([0-9]{1,2})\s*([/.-])\2?\s*([0-9]{1,2})\s*\2{1,2}\s*([0-9]{4}|[0-9]{2})(?![0-9])"#
    private static let yearFirstPattern = #"(?<![0-9])([0-9]{4})-([0-9]{1,2})-([0-9]{1,2})(?![0-9])"#
    private static let namedMonthPattern = #"(?<![0-9])([0-9]{1,2})[\s-]*(\p{L}{3,9})[\s.,-]*([0-9]{4}|[0-9]{2})(?![0-9]|[:.][0-9])"#
    private static let fourDigitYearPattern = #"(?<![0-9])(?:19|20)[0-9]{2}(?![0-9])"#
    private static let colonTimePattern = #"(?<![0-9:.])([01]?[0-9]|2[0-3]):([0-5][0-9])(?![0-9])"# + timeEndingPattern
    private static let dotTimePattern = #"(?<![0-9:.])([01]?[0-9]|2[0-3])\.([0-5][0-9])(?![0-9])"# + timeEndingPattern
    /// Optional seconds, then the A or P of "AM" or "PM".
    private static let timeEndingPattern = #"(?:[:.][0-5][0-9])?(?:\s?([AP])\.?M(?!\p{L}))?"#
    private static let afternoonMarker = "P"
    private static let hoursPerHalfDay = 12
    /// Added to two-digit years.
    private static let century = 2000
    private static let noon = Time(hour: 12, minute: 0)
    private static let monthNames: [[String]] = [
        ["jan", "januari", "january"], ["feb", "februari", "february"], ["mar", "maret", "march"],
        ["apr", "april"], ["mei", "may"], ["jun", "juni", "june"], ["jul", "juli", "july"],
        ["agu", "ags", "agt", "agustus", "aug", "august"], ["sep", "sept", "september"],
        ["okt", "oktober", "oct", "october"], ["nov", "november"], ["des", "desember", "dec", "december"],
    ]

    // MARK: - Types

    private struct Day {
        let year: Int
        let month: Int
        let day: Int
    }

    private struct Time {
        let hour: Int
        let minute: Int
    }

    private struct DayMatch {
        let day: Day
        let range: Range<String.Index>
    }

    private struct Reading {
        let date: Date
        let hasTime: Bool
    }

    // MARK: - Properties

    private let calendar: Calendar
    private let now: @Sendable () -> Date
    private let dayFirst = TextPattern(dayFirstPattern)
    private let yearFirst = TextPattern(yearFirstPattern)
    private let namedMonth = TextPattern(namedMonthPattern)
    private let fourDigitYear = TextPattern(fourDigitYearPattern)
    private let timePatterns = [TextPattern(colonTimePattern), TextPattern(dotTimePattern)]

    /// Creates the reader.
    init(calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.calendar = calendar
        self.now = now
    }

    // MARK: - Reading

    /// Returns the first past date with a time, else the first past date, else nil.
    func date(in rows: [String]) -> Date? {
        best(of: readings(in: rows, findDays: patternDays)) ?? best(of: readings(in: rows, findDays: detectedDays))
    }

    /// Whether `row` contains a date in one of the known patterns.
    func containsDate(_ row: String) -> Bool {
        !patternDays(in: row).isEmpty
    }

    private func best(of readings: [Reading]) -> Date? {
        (readings.first(where: \.hasTime) ?? readings.first)?.date
    }

    private func readings(in rows: [String], findDays: (String) -> [DayMatch]) -> [Reading] {
        let currentTime = now()
        return rows.indices
            .filter { !KeywordText.containsAny(ReceiptRules.registrationKeywords, in: rows[$0]) }
            .flatMap { index in
                findDays(rows[index]).compactMap { match in
                    reading(of: match, in: rows, at: index, currentTime: currentTime)
                }
            }
            .filter { $0.date <= currentTime }
    }

    private func reading(of match: DayMatch, in rows: [String], at index: Int, currentTime: Date) -> Reading? {
        if let time = time(near: match, in: rows, at: index) {
            return date(match.day, time).map { Reading(date: $0, hasTime: true) }
        }
        guard let noonDate = date(match.day, Self.noon) else { return nil }
        let isToday = calendar.isDate(noonDate, inSameDayAs: currentTime)
        return Reading(date: isToday ? currentTime : noonDate, hasTime: false)
    }

    // MARK: - Time

    /// The time after the date on its row, else before it, else on the next row unless that has its own date.
    private func time(near match: DayMatch, in rows: [String], at index: Int) -> Time? {
        let row = rows[index]
        if let time = time(in: String(row[match.range.upperBound...])) ?? time(in: String(row[..<match.range.lowerBound])) {
            return time
        }
        guard rows.indices.contains(index + 1), !containsDate(rows[index + 1]) else { return nil }
        return time(in: rows[index + 1])
    }

    private func time(in text: String) -> Time? {
        for pattern in timePatterns {
            guard
                let match = pattern.matches(in: text).first,
                let hour = number(match[1], in: text),
                let minute = number(match[2], in: text)
            else {
                continue
            }
            let marker = match[3].map { text[$0].uppercased() }
            return Time(hour: Self.hourOfDay(hour, marker: marker), minute: minute)
        }
        return nil
    }

    /// Turns a 12-hour clock's hour into the hour of the day; hours that are already past 12 stay.
    private static func hourOfDay(_ hour: Int, marker: String?) -> Int {
        guard let marker, (1...hoursPerHalfDay).contains(hour) else { return hour }
        return hour % hoursPerHalfDay + (marker == afternoonMarker ? hoursPerHalfDay : 0)
    }

    // MARK: - Days

    private func patternDays(in row: String) -> [DayMatch] {
        let dayFirstDays = dayFirst.matches(in: row).compactMap {
            dayMatch($0, in: row, year: number($0[4], in: row), month: number($0[3], in: row), day: number($0[1], in: row))
        }
        let yearFirstDays = yearFirst.matches(in: row).compactMap {
            dayMatch($0, in: row, year: number($0[1], in: row), month: number($0[2], in: row), day: number($0[3], in: row))
        }
        let namedMonthDays = namedMonth.matches(in: row).compactMap {
            dayMatch($0, in: row, year: number($0[3], in: row), month: month($0[2], in: row), day: number($0[1], in: row))
        }
        return (dayFirstDays + yearFirstDays + namedMonthDays).sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    /// Dates only the system detector knows. It guesses, so its text must contain a full year,
    /// and rows with an impossible date such as 31/02/2026 are left out.
    private func detectedDays(in row: String) -> [DayMatch] {
        guard ![dayFirst, yearFirst, namedMonth].contains(where: { $0.isFound(in: row) }) else { return [] }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return [] }
        // The detector answers in the device's time zone.
        var deviceCalendar = Calendar(identifier: .gregorian)
        deviceCalendar.timeZone = .current
        return detector.matches(in: row, range: NSRange(row.startIndex..., in: row)).compactMap { match in
            guard
                let date = match.date,
                let range = Range(match.range, in: row),
                let yearRange = fourDigitYear.matches(in: String(row[range])).first?.first ?? nil,
                !yearRange.isEmpty
            else {
                return nil
            }
            let parts = deviceCalendar.dateComponents([.year, .month, .day], from: date)
            guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
            // The detected text can include the time, so an empty range keeps all of it in the time search.
            return DayMatch(day: Day(year: year, month: month, day: day), range: range.lowerBound..<range.lowerBound)
        }
    }

    private func dayMatch(_ match: TextPattern.Match, in row: String, year: Int?, month: Int?, day: Int?) -> DayMatch? {
        guard let range = match[0], let year, let month, let day else { return nil }
        let fullYear = year < 100 ? Self.century + year : year
        let result = Day(year: fullYear, month: month, day: day)
        guard date(result, Self.noon) != nil else { return nil }
        return DayMatch(day: result, range: range)
    }

    // MARK: - Conversion

    private func date(_ day: Day, _ time: Time) -> Date? {
        let components = DateComponents(
            year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute
        )
        guard components.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: components)
    }

    private func number(_ range: Range<String.Index>?, in text: String) -> Int? {
        range.flatMap { Int(text[$0]) }
    }

    private func month(_ range: Range<String.Index>?, in text: String) -> Int? {
        guard let range else { return nil }
        let name = text[range].lowercased()
        return Self.monthNames.firstIndex { $0.contains(name) }.map { $0 + 1 }
    }
}

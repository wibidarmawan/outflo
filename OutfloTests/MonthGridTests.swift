//
//  MonthGridTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

/// Pins where a month's dates land in the calendar, for weeks that start on Monday and on Sunday.
@MainActor
@Suite struct MonthGridTests {
    // MARK: - Constants

    private static let sunday = 1
    private static let monday = 2

    // MARK: - Fixtures

    private func calendar(firstWeekday: Int) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func grid(year: Int, month: Int, firstWeekday: Int) throws -> MonthGrid {
        let calendar = try calendar(firstWeekday: firstWeekday)
        let start = try #require(calendar.date(from: DateComponents(year: year, month: month, day: 1)))
        let dayNumbers = try #require(calendar.range(of: .day, in: .month, for: start))
        let days = try dayNumbers.map { number in
            let date = try #require(calendar.date(byAdding: .day, value: number - 1, to: start))
            return DailyTotal(date: date, total: 0, byCategory: [:], isFuture: false)
        }
        return MonthGrid(days: days, calendar: calendar)
    }

    // MARK: - Tests

    @Test func fiveRowMonth() throws {
        let mondayFirst = try grid(year: 2026, month: 12, firstWeekday: Self.monday)
        #expect(mondayFirst.leadingBlankCount == 1)
        #expect(mondayFirst.rowCount == 5)
        #expect(mondayFirst.cellHeight == 42)

        let sundayFirst = try grid(year: 2026, month: 12, firstWeekday: Self.sunday)
        #expect(sundayFirst.leadingBlankCount == 2)
        #expect(sundayFirst.rowCount == 5)
    }

    @Test func sixRowMonthUsesShorterCells() throws {
        let mondayFirst = try grid(year: 2026, month: 11, firstWeekday: Self.monday)
        #expect(mondayFirst.leadingBlankCount == 6)
        #expect(mondayFirst.rowCount == 6)
        #expect(mondayFirst.cellHeight == 34)

        let sundayFirst = try grid(year: 2026, month: 11, firstWeekday: Self.sunday)
        #expect(sundayFirst.leadingBlankCount == 0)
        #expect(sundayFirst.rowCount == 5)
        #expect(sundayFirst.cellHeight == 42)
    }

    @Test func fourRowMonth() throws {
        let mondayFirst = try grid(year: 2027, month: 2, firstWeekday: Self.monday)
        #expect(mondayFirst.leadingBlankCount == 0)
        #expect(mondayFirst.rowCount == 4)
        #expect(mondayFirst.cellHeight == 42)
    }

    @Test func weekdaySymbolsStartOnTheFirstWeekday() throws {
        let indonesian = Locale(identifier: "id")
        let mondayFirst = MonthGrid.weekdaySymbols(calendar: try calendar(firstWeekday: Self.monday), locale: indonesian)
        let sundayFirst = MonthGrid.weekdaySymbols(calendar: try calendar(firstWeekday: Self.sunday), locale: indonesian)

        #expect(mondayFirst.count == 7)
        #expect(mondayFirst.first == "Sen")
        #expect(mondayFirst.last == "Min")
        #expect(sundayFirst.first == "Min")
        #expect(sundayFirst.last == "Sab")
    }
}

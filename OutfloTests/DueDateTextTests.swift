//
//  DueDateTextTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

/// Pins a date with its relative day in both languages, with today on 25 December 2026.
@MainActor
@Suite struct DueDateTextTests {
    // MARK: - Fixtures

    private let calendar: Calendar

    init() throws {
        var jakarta = Calendar(identifier: .gregorian)
        jakarta.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        calendar = jakarta
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    private func detail(_ due: Date, language: AppLanguage) throws -> String {
        // Late in the evening, so counting hours instead of days would be one off.
        DueDateText.detail(for: due, today: try date(2026, 12, 25, hour: 23), calendar: calendar, language: language)
    }

    // MARK: - Tests

    @Test func daysLeftFollowTheDate() throws {
        #expect(try detail(date(2027, 1, 10), language: .indonesian) == "10 Jan 2027 · 16 hari lagi")
        #expect(try detail(date(2027, 1, 10), language: .english) == "Jan 10, 2027 · in 16 days")
    }

    @Test func todayAndTomorrowAreWords() throws {
        #expect(try detail(date(2026, 12, 25), language: .indonesian) == "25 Des 2026 · Hari ini")
        #expect(try detail(date(2026, 12, 26), language: .english) == "Dec 26, 2026 · Tomorrow")
    }

    @Test func daysLeftStopAfterThirty() throws {
        #expect(try detail(date(2027, 1, 24), language: .english) == "Jan 24, 2027 · in 30 days")
        #expect(try detail(date(2027, 1, 25), language: .english) == "Jan 25, 2027")
    }

    @Test func aPassedDateStandsAlone() throws {
        #expect(try detail(date(2026, 12, 22), language: .indonesian) == "22 Des 2026")
    }
}

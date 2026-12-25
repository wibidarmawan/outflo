//
//  DebtDueTextTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

/// Pins a debt row's second line in both languages, with today on 24 December 2026.
@MainActor
@Suite struct DebtDueTextTests {
    // MARK: - Fixtures

    private let calendar: Calendar

    init() throws {
        var jakarta = Calendar(identifier: .gregorian)
        jakarta.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        calendar = jakarta
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    private func debt(due: Date, installment: Decimal?) -> Debt {
        Debt(
            name: "Bank",
            remainingAmount: 1_000_000,
            dueDate: due,
            dueDay: calendar.component(.day, from: due),
            repeatsMonthly: true,
            monthlyInstallment: installment,
            createdAt: due
        )
    }

    private func detail(due: Date, installment: Decimal? = nil, isHidden: Bool = false, language: AppLanguage) throws -> String {
        DebtDueText.detail(
            for: debt(due: due, installment: installment),
            today: try date(2026, 12, 24),
            calendar: calendar,
            mask: AmountMask(isHidden: isHidden, language: language)
        )
    }

    // MARK: - Tests

    @Test func daysLeftFollowTheDate() throws {
        #expect(try detail(due: date(2027, 1, 5), language: .indonesian) == "5 Jan 2027 · 12 hari lagi")
        #expect(try detail(due: date(2027, 1, 5), language: .english) == "Jan 5, 2027 · in 12 days")
    }

    @Test func todayAndTomorrowAreWords() throws {
        #expect(try detail(due: date(2026, 12, 24), language: .indonesian).hasSuffix(" · Hari ini"))
        #expect(try detail(due: date(2026, 12, 25), language: .indonesian).hasSuffix(" · Besok"))
        #expect(try detail(due: date(2026, 12, 24), language: .english).hasSuffix(" · Today"))
        #expect(try detail(due: date(2026, 12, 25), language: .english).hasSuffix(" · Tomorrow"))
    }

    @Test func daysLeftStopAfterThirty() throws {
        #expect(try detail(due: date(2027, 1, 23), language: .english) == "Jan 23, 2027 · in 30 days")
        #expect(try detail(due: date(2027, 1, 24), language: .english) == "Jan 24, 2027")
        #expect(try detail(due: date(2027, 1, 24), language: .indonesian) == "24 Jan 2027")
    }

    @Test func installmentReplacesTheDaysLeft() throws {
        #expect(try detail(due: date(2027, 1, 20), installment: 500_000, language: .indonesian) == "20 Jan 2027 · Rp500.000/bulan")
        #expect(try detail(due: date(2027, 1, 20), installment: 500_000, language: .english) == "Jan 20, 2027 · Rp500,000/month")
    }

    @Test func hiddenInstallmentShowsDots() throws {
        let due = try date(2027, 1, 20)
        #expect(try detail(due: due, installment: 500_000, isHidden: true, language: .indonesian) == "20 Jan 2027 · ••••••/bulan")
        #expect(try detail(due: due, installment: 500_000, isHidden: true, language: .english) == "Jan 20, 2027 · ••••••/month")
    }

    @Test func overdueShowsOnlyTheDate() throws {
        #expect(try detail(due: date(2026, 12, 20), language: .indonesian) == "20 Des 2026")
        #expect(try detail(due: date(2026, 12, 20), language: .english) == "Dec 20, 2026")
    }

    @Test func voiceOverHearsTheFullInstallmentUnlessHidden() throws {
        let due = debt(due: try date(2027, 1, 20), installment: 500_000)
        let today = try date(2026, 12, 24)
        let shown = DebtDueText.spokenDetail(
            for: due, today: today, calendar: calendar, mask: AmountMask(isHidden: false, language: .english)
        )
        let hidden = DebtDueText.spokenDetail(
            for: due, today: today, calendar: calendar, mask: AmountMask(isHidden: true, language: .english)
        )
        #expect(shown == "Jan 20, 2027 · Rp500,000/month")
        #expect(hidden == "Jan 20, 2027 · Amount hidden/month")
    }
}

//
//  SummaryRowsTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

/// Pins what Summary's panel lists and how a day looks in the calendar.
@MainActor
@Suite struct SummaryRowsTests {
    // MARK: - Fixtures

    private let salary = Domain.Category(name: "Gaji", origin: .user, colorKey: .green, symbolName: "tag.fill", kind: .income)
    private let bonus = Domain.Category(name: "Bonus", origin: .user, colorKey: .yellow, symbolName: "tag.fill", kind: .income)
    private let firstDay = Date(timeIntervalSince1970: 1_800_000_000)

    private func day(_ offset: Int, _ byCategory: [UUID?: Decimal], isFuture: Bool = false) -> DailyTotal {
        DailyTotal(
            date: firstDay.addingTimeInterval(Double(offset) * 86_400),
            total: byCategory.values.reduce(0, +),
            byCategory: byCategory,
            isFuture: isFuture
        )
    }

    private func incomeSummary(categories: [Domain.Category?], days: [DailyTotal]) -> MonthlySummary {
        let total = days.reduce(0) { $0 + $1.total }
        return MonthlySummary(
            monthStart: firstDay,
            kind: .income,
            total: total,
            incomeTotal: total,
            expenseTotal: 0,
            averagePerDay: total,
            peakDay: days.first,
            categories: categories.map { CategoryTotal(category: $0, total: 1, share: 0) },
            days: days,
            pendingCount: 0
        )
    }

    // MARK: - Categories

    @Test(arguments: [(count: 0, beside: 0, below: 0), (3, 3, 0), (4, 4, 0), (7, 4, 3)])
    func splitKeepsFourBeside(count: Int, beside: Int, below: Int) {
        let categories = (0..<count).map { index in
            CategoryTotal(category: index == 0 ? nil : salary, total: Decimal(count - index), share: 0)
        }
        let split = CategorySplit(categories)

        #expect(split.beside.count == beside)
        #expect(split.below.count == below)
        #expect(split.beside + split.below == categories)
    }

    @Test func hiddenSpokenValueKeepsOnlyTheShare() {
        let item = CategoryTotal(category: salary, total: 812_400, share: 0.364)

        #expect(item.spokenValue(mask: AmountMask(isHidden: true, language: .english)) == "Amount hidden, 36.4%")
        #expect(item.spokenValue(mask: AmountMask(isHidden: false, language: .english)) == "Rp812,400, 36.4%")
    }

    // MARK: - Income rows

    @Test func incomeRowsFollowDayThenCategory() {
        let rows = IncomeDayRow.rows(from: incomeSummary(
            categories: [salary, bonus],
            days: [day(0, [bonus.id: 100, salary.id: 50]), day(1, [:]), day(2, [salary.id: 200])]
        ))

        #expect(rows.map(\.category) == [salary, bonus, salary])
        #expect(rows.map(\.amount) == [50, 100, 200])
        #expect(rows.map(\.day) == [day(0, [:]).date, day(0, [:]).date, day(2, [:]).date])
    }

    @Test func largestIncomeRowFillsTheBar() {
        let rows = IncomeDayRow.rows(from: incomeSummary(
            categories: [salary, bonus],
            days: [day(0, [bonus.id: 100, salary.id: 400])]
        ))

        #expect(rows.map(\.fraction) == [1, 0.25])
    }

    @Test func missingCategoriesKeepSeparateRows() {
        let rows = IncomeDayRow.rows(from: incomeSummary(
            categories: [nil, nil],
            days: [day(0, [nil: 100, UUID(): 50])]
        ))

        #expect(rows.count == 2)
        #expect(Set(rows.map(\.id)).count == 2)
        #expect(rows.allSatisfy { $0.category == nil })
    }

    // MARK: - Calendar days

    @Test func futureDayWithTransactionsIsShown() {
        let future = day(5, [salary.id: 100], isFuture: true)

        #expect(CalendarDayStyle(day: future, average: 100, kind: .income) == .filled(.two))
        #expect(CalendarDayStyle(day: day(6, [:], isFuture: true), average: 100, kind: .income) == .future)
        #expect(IncomeDayRow.rows(from: incomeSummary(categories: [salary], days: [future])).map(\.day) == [future.date])
    }

    @Test func emptyDaysDifferByKind() {
        #expect(CalendarDayStyle(day: day(0, [:]), average: 100, kind: .expense) == .zero)
        #expect(CalendarDayStyle(day: day(0, [:]), average: 100, kind: .income) == .blank)
    }
}

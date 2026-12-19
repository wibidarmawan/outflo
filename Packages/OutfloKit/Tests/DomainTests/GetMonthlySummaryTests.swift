//
//  GetMonthlySummaryTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct GetMonthlySummaryTests {
    private typealias Fixtures = TransactionFixtures
    private static let now = Fixtures.jakarta(2026, 12, 18, 12, 0)
    private let food = Domain.Category(name: "Food & Beverage", origin: .bca, colorKey: .orange, symbolName: "fork.knife")
    private let transport = Domain.Category(name: "Transportation", origin: .bca, colorKey: .blue, symbolName: "car.fill")

    private func summary(_ transactions: [Transaction], month: Date = now) async throws -> MonthlySummary {
        let getSummary = GetMonthlySummary(
            transactions: FakeTransactionRepository(transactions),
            categories: FakeCategoryRepository([food, transport]),
            calendar: Fixtures.jakartaCalendar,
            now: { Self.now }
        )
        return try await getSummary(monthContaining: month)
    }

    @Test func totalsIncludePendingAndConfirmed() async throws {
        let pending = Fixtures.make(amount: 10_000, date: Fixtures.jakarta(2026, 12, 2), status: .pending)
        let confirmed = Fixtures.make(amount: 5_000, date: Fixtures.jakarta(2026, 12, 3), status: .confirmed)

        let result = try await summary([pending, confirmed])

        #expect(result.total == 15_000)
        #expect(result.pendingCount == 1)
    }

    @Test func unrecognizedWithoutAmountIsExcluded() async throws {
        let recognized = Fixtures.make(amount: 10_000, date: Fixtures.jakarta(2026, 12, 2))
        let unrecognized = Fixtures.make(amount: nil, date: Fixtures.jakarta(2026, 12, 2), parseResult: .unrecognized)

        let result = try await summary([recognized, unrecognized])

        #expect(result.total == 10_000)
        #expect(result.categories.map(\.total) == [10_000])
    }

    @Test func fixedUnrecognizedCountsInTotal() async throws {
        let fixed = Fixtures.make(amount: 50_000, date: Fixtures.jakarta(2026, 12, 5), status: .pending, parseResult: .unrecognized)

        let result = try await summary([fixed])

        #expect(result.total == 50_000)
    }

    @Test func monthBoundaryUsesInjectedTimeZone() async throws {
        let lastMinuteOfDecember = Fixtures.make(amount: 1_000, date: Fixtures.jakarta(2026, 12, 31, 23, 59))
        let firstMinuteOfJanuary = Fixtures.make(amount: 2_000, date: Fixtures.jakarta(2027, 1, 1, 0, 1))

        let december = try await summary([lastMinuteOfDecember, firstMinuteOfJanuary])
        let january = try await summary([lastMinuteOfDecember, firstMinuteOfJanuary], month: Fixtures.jakarta(2027, 1, 10))

        #expect(december.total == 1_000)
        #expect(january.total == 2_000)
        #expect(december.monthStart == Fixtures.jakarta(2026, 12, 1, 0, 0))
    }

    @Test func averageUsesElapsedDays() async throws {
        let transaction = Fixtures.make(amount: 2_199_200, date: Fixtures.jakarta(2026, 12, 10))

        let result = try await summary([transaction])

        #expect(result.averagePerDay == Decimal(string: "122177.78"))
        #expect(result.peakDay?.date == Fixtures.jakarta(2026, 12, 10, 0, 0))
        #expect(result.peakDay?.total == 2_199_200)
    }

    @Test func pastMonthAveragesOverWholeMonth() async throws {
        let november = Fixtures.make(amount: 300_000, date: Fixtures.jakarta(2026, 11, 15))

        let result = try await summary([november], month: Fixtures.jakarta(2026, 11, 1))

        #expect(result.averagePerDay == 10_000)
        #expect(result.days.allSatisfy { !$0.isFuture })
    }

    @Test func emptyMonthHasNoPeakDay() async throws {
        let result = try await summary([])

        #expect(result.total == 0)
        #expect(result.peakDay == nil)
        #expect(result.categories.isEmpty)
    }

    @Test func daysCoverWholeMonthWithFutureFlags() async throws {
        let first = Fixtures.make(amount: 1_000, date: Fixtures.jakarta(2026, 12, 1, 8), categoryID: food.id)
        let second = Fixtures.make(amount: 2_000, date: Fixtures.jakarta(2026, 12, 1, 20), categoryID: transport.id)

        let result = try await summary([first, second])

        #expect(result.days.count == 31)
        #expect(result.days.count(where: \.isFuture) == 13)
        let firstDay = try #require(result.days.first)
        #expect(firstDay.total == 3_000)
        #expect(firstDay.byCategory == [food.id: 1_000, transport.id: 2_000])
    }

    @Test func categoriesSortedByTotalWithShares() async throws {
        let transactions = [
            Fixtures.make(amount: 10_000, date: Fixtures.jakarta(2026, 12, 2), categoryID: food.id),
            Fixtures.make(amount: 30_000, date: Fixtures.jakarta(2026, 12, 3), categoryID: transport.id),
            Fixtures.make(amount: 7_000, date: Fixtures.jakarta(2026, 12, 4), categoryID: nil),
        ]

        let result = try await summary(transactions)

        #expect(result.categories.map(\.category) == [transport, food, nil])
        #expect(result.categories.map(\.total) == [30_000, 10_000, 7_000])
        let shareSum = result.categories.map(\.share).reduce(0, +)
        #expect(abs(shareSum - 1) < 0.0001)
    }
}

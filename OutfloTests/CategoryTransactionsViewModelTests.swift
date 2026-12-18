//
//  CategoryTransactionsViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct CategoryTransactionsViewModelTests {
    // MARK: - Fixtures

    private let calendar: Calendar
    private let now: Date
    private let container: AppContainer

    init() throws {
        var jakarta = Calendar(identifier: .gregorian)
        jakarta.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        calendar = jakarta
        let fixedNow = try #require(jakarta.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 12)))
        now = fixedNow
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(
            store: try OutfloStore.makeContainer(inMemory: true),
            defaults: defaults,
            calendar: jakarta,
            now: { fixedNow }
        )
    }

    private func makeViewModel(scope: TransactionScope) -> CategoryTransactionsViewModel {
        CategoryTransactionsViewModel(
            scope: scope,
            getTransactions: container.getTransactions,
            getCategories: container.getCategories,
            changes: StoreChangeSignal(center: NotificationCenter()),
            calendar: calendar
        )
    }

    private func logSpending(_ body: String, hoursAgo: Int) async throws {
        let date = try #require(calendar.date(byAdding: .hour, value: -hoursAgo, to: now))
        let notification = IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date)
        _ = try await container.logTransactionFromNotification(notification)
    }

    // MARK: - Tests

    @Test func categoryScopeListsOnlyThatCategory() async throws {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 2)
        let categories = try await container.getCategories()
        let groceries = try #require(categories.first { $0.name == "Groceries" })
        let monthStart = try #require(calendar.dateInterval(of: .month, for: now)).start
        let viewModel = makeViewModel(scope: .category(id: groceries.id, monthStart: monthStart))

        await viewModel.load()

        #expect(viewModel.rows.map(\.transaction.amount) == [7_500])
        #expect(viewModel.rows.first?.category == groceries)
    }

    @Test func dayScopeListsOnlyThatDayNewestFirst() async throws {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 2)
        try await logSpending("You spent IDR 50,000.00 at Transportation.", hoursAgo: 24)
        let viewModel = makeViewModel(scope: .day(calendar.startOfDay(for: now)))

        await viewModel.load()

        #expect(viewModel.rows.map(\.transaction.amount) == [7_500, 31_000])
    }

    @Test func unrecognizedWithoutAmountIsLeftOut() async throws {
        try await logSpending("You received IDR 500,000.00 from someone.", hoursAgo: 1)
        let viewModel = makeViewModel(scope: .day(calendar.startOfDay(for: now)))

        await viewModel.load()

        #expect(viewModel.rows.isEmpty)
        #expect(viewModel.hasLoaded)
    }
}

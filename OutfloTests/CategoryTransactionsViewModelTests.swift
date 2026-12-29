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

    private func makeViewModel(scope: TransactionScope, expectsFilter: Bool = false) -> CategoryTransactionsViewModel {
        CategoryTransactionsViewModel(
            scope: scope,
            expectsFilter: expectsFilter,
            getTransactions: container.getTransactions,
            getCategories: container.getCategories,
            getWallets: container.getWallets,
            filterByCategory: container.filterByCategory,
            changes: StoreChangeSignal(center: NotificationCenter()),
            calendar: calendar
        )
    }

    private func logSpending(_ body: String, hoursAgo: Int) async throws {
        let date = try #require(calendar.date(byAdding: .hour, value: -hoursAgo, to: now))
        let notification = IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date)
        _ = try await container.logTransactionFromNotification(notification)
    }

    private func transactions() async throws -> [Transaction] {
        try await container.getTransactions(monthContaining: now)
    }

    // MARK: - Tests

    @Test func categoryScopeListsOnlyThatCategory() async throws {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 2)
        let categories = try await container.getCategories()
        let groceries = try #require(categories.first { $0.name == "Groceries" })
        let monthStart = try #require(calendar.dateInterval(of: .month, for: now)).start
        let viewModel = makeViewModel(scope: .category(id: groceries.id, monthStart: monthStart, kind: .expense))

        await viewModel.load()

        #expect(viewModel.rows.map(\.transaction.amount) == [7_500])
        #expect(viewModel.rows.first?.category == groceries)
    }

    @Test func dayScopeListsOnlyThatDayNewestFirst() async throws {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 2)
        try await logSpending("You spent IDR 50,000.00 at Transportation.", hoursAgo: 24)
        let viewModel = makeViewModel(scope: .day(calendar.startOfDay(for: now), kind: .expense))

        await viewModel.load()

        #expect(viewModel.rows.map(\.transaction.amount) == [7_500, 31_000])
    }

    @Test func drillInFiltersByKind() async throws {
        try await logSpending("You received IDR 11,000,000.00 from SENDER.", hoursAgo: 1)
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 2)
        var expense = try #require(try await transactions().first { $0.kind == .expense })
        expense.categoryID = nil
        try await container.updateTransaction(expense)
        let monthStart = try #require(calendar.dateInterval(of: .month, for: now)).start
        let today = calendar.startOfDay(for: now)

        let uncategorizedExpenses = makeViewModel(scope: .category(id: nil, monthStart: monthStart, kind: .expense))
        let uncategorizedIncome = makeViewModel(scope: .category(id: nil, monthStart: monthStart, kind: .income))
        let todaysIncome = makeViewModel(scope: .day(today, kind: .income))
        await uncategorizedExpenses.load()
        await uncategorizedIncome.load()
        await todaysIncome.load()

        #expect(uncategorizedExpenses.rows.map(\.transaction.amount) == [7_500])
        #expect(uncategorizedIncome.rows.map(\.transaction.amount) == [11_000_000])
        #expect(todaysIncome.rows.map(\.transaction.amount) == [11_000_000])
    }

    @Test func drillInSkipsUncountedRows() async throws {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        try await logSpending("Your card was used.", hoursAgo: 2)
        var unrecognized = try #require(try await transactions().first { $0.parseResult == .unrecognized })
        unrecognized.amount = 500_000
        unrecognized.kind = .expense
        try await container.updateTransaction(unrecognized)
        let viewModel = makeViewModel(scope: .day(calendar.startOfDay(for: now), kind: .expense))

        await viewModel.load()

        #expect(viewModel.rows.map(\.transaction.amount) == [7_500])
    }

    @Test func unrecognizedWithoutAmountIsLeftOut() async throws {
        try await logSpending("Your card was used.", hoursAgo: 1)
        let viewModel = makeViewModel(scope: .day(calendar.startOfDay(for: now), kind: .expense))

        await viewModel.load()

        #expect(viewModel.rows.isEmpty)
        #expect(viewModel.hasLoaded)
    }

    @Test func drillInShowsWalletsAndSkipsEditingAdjustments() async throws {
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        let viewModel = makeViewModel(scope: .day(calendar.startOfDay(for: now), kind: .expense))
        let adjustment = Transaction(
            amount: -5_000,
            date: now,
            status: .confirmed,
            source: .manual,
            parseResult: .ok,
            createdAt: now,
            kind: .adjustment,
            walletID: bca.id
        )

        await viewModel.load()

        let expense = try #require(viewModel.rows.first?.transaction)
        #expect(expense.walletID == bca.id)
        #expect(viewModel.walletsByID[bca.id]?.name == "BCA")
        #expect(viewModel.canEdit(expense))
        #expect(!viewModel.canEdit(adjustment))
    }

    // MARK: - Total and filter

    /// Today's list with Groceries 7,500 and Food & Beverage 31,000, loaded.
    private func loadedDay() async throws -> CategoryTransactionsViewModel {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 2)
        let viewModel = makeViewModel(scope: .day(calendar.startOfDay(for: now), kind: .expense))
        await viewModel.load()
        return viewModel
    }

    private func item(_ total: Decimal, in viewModel: CategoryTransactionsViewModel) throws -> CategoryTotal {
        try #require(viewModel.categoryTotals.first { $0.total == total })
    }

    @Test func dayStartsWithEveryCategorySelected() async throws {
        let viewModel = try await loadedDay()

        #expect(viewModel.total == 38_500)
        #expect(viewModel.transactionCount == 2)
        #expect(viewModel.selectedCategoryCount == 2)
        #expect(viewModel.categoryTotals.allSatisfy(viewModel.isSelected))
        #expect(!viewModel.isFiltered)
        #expect(viewModel.canFilter)
        #expect(viewModel.showsTotal)
    }

    @Test func togglingHidesAndShowsACategory() async throws {
        let viewModel = try await loadedDay()
        let food = try item(31_000, in: viewModel)

        viewModel.toggle(food)

        #expect(viewModel.rows.map(\.transaction.amount) == [7_500])
        #expect(viewModel.total == 7_500)
        #expect(viewModel.transactionCount == 2)
        #expect(!viewModel.isSelected(food))
        #expect(viewModel.isFiltered)

        viewModel.toggle(food)

        #expect(viewModel.total == 38_500)
        #expect(!viewModel.isFiltered)
    }

    @Test func toggleAllClearsThenSelects() async throws {
        let viewModel = try await loadedDay()

        viewModel.toggleAll()

        #expect(viewModel.rows.isEmpty)
        #expect(viewModel.total == 0)
        #expect(viewModel.selectedCategoryCount == 0)
        #expect(viewModel.showsTotal)

        viewModel.toggleAll()

        #expect(viewModel.total == 38_500)
        #expect(!viewModel.isFiltered)
    }

    @Test func filterSurvivesAReload() async throws {
        let viewModel = try await loadedDay()
        viewModel.toggle(try item(31_000, in: viewModel))
        try await logSpending("You spent IDR 50,000.00 at Transportation.", hoursAgo: 3)

        await viewModel.load()

        #expect(viewModel.rows.map(\.transaction.amount) == [7_500, 50_000])
        #expect(viewModel.total == 57_500)
    }

    @Test func filterButtonStaysWhileACategoryIsHidden() async throws {
        let viewModel = try await loadedDay()
        viewModel.toggle(try item(31_000, in: viewModel))
        let groceries = try #require(viewModel.rows.first?.transaction)
        try await container.deleteTransaction(id: groceries.id)

        await viewModel.load()

        #expect(viewModel.categoryTotals.count == 1)
        #expect(viewModel.canFilter)

        viewModel.selectAll()

        #expect(viewModel.rows.map(\.transaction.amount) == [31_000])
        #expect(!viewModel.canFilter)
    }

    @Test func filterButtonIsThereBeforeTheFirstLoad() {
        let today = calendar.startOfDay(for: now)

        #expect(makeViewModel(scope: .day(today, kind: .expense), expectsFilter: true).canFilter)
        #expect(!makeViewModel(scope: .day(today, kind: .expense), expectsFilter: false).canFilter)
    }

    @Test func loadedCategoriesDecideOverTheExpectation() async throws {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        let viewModel = makeViewModel(scope: .day(calendar.startOfDay(for: now), kind: .expense), expectsFilter: true)

        await viewModel.load()

        #expect(!viewModel.canFilter)
    }

    @Test func oneCategoryNeedsNoFilter() async throws {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        let viewModel = makeViewModel(scope: .day(calendar.startOfDay(for: now), kind: .expense))

        await viewModel.load()

        #expect(!viewModel.canFilter)
        #expect(viewModel.showsTotal)
    }

    @Test func categoryScopeHasNoTotalOrFilter() async throws {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 1)
        let category = try #require(try await transactions().first?.categoryID)
        let monthStart = try #require(calendar.dateInterval(of: .month, for: now)).start
        let viewModel = makeViewModel(scope: .category(id: category, monthStart: monthStart, kind: .expense))

        await viewModel.load()

        #expect(viewModel.rows.count == 1)
        #expect(!viewModel.showsTotal)
        #expect(!viewModel.canFilter)
    }
}

//
//  TransactionsViewModelTests.swift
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
@Suite struct TransactionsViewModelTests {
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

    private func makeViewModel() -> TransactionsViewModel {
        makeViewModel(clock: TestClock(now))
    }

    private func makeViewModel(clock: TestClock, getWallets: GetWallets? = nil) -> TransactionsViewModel {
        TransactionsViewModel(
            getTransactions: container.getTransactions,
            deleteTransaction: container.deleteTransaction,
            getCategories: container.getCategories,
            getWallets: getWallets ?? container.getWallets,
            getMoneyOwed: container.getMoneyOwed,
            changes: StoreChangeSignal(center: NotificationCenter()),
            calendar: calendar,
            now: { clock.now }
        )
    }

    private func logSpending(_ body: String, hoursAgo: Int) async throws {
        let date = try #require(calendar.date(byAdding: .hour, value: -hoursAgo, to: now))
        let notification = IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date)
        _ = try await container.logTransactionFromNotification(notification)
    }

    /// Lends 500,000 to Budi from a new BCA wallet and records all of it back; returns the loan.
    private func addRepaidLoan() async throws -> (walletID: UUID, loan: Domain.Transaction) {
        let wallet = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 1_000_000)
        let loan = try await container.saveMoneyOwedTransfer(
            id: nil, amount: 500_000, date: now, note: nil,
            party: .new(name: "Budi"), direction: .lent(fromWalletID: wallet.id)
        )
        let personID = try #require(loan.moneyOwedID)
        _ = try await container.saveMoneyOwedTransfer(
            id: nil, amount: 500_000, date: now, note: nil,
            party: .existing(id: personID), direction: .returned(toWalletID: wallet.id)
        )
        return (wallet.id, loan)
    }

    // MARK: - Tests

    @Test func groupsByDayNewestFirst() async throws {
        try await logSpending("You spent IDR 50,000.00 at Transportation.", hoursAgo: 26)
        try await logSpending("You spent IDR 7,500.00 at Groceries.", hoursAgo: 2)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 1)
        try await logSpending("Your card was used.", hoursAgo: 3)
        let viewModel = makeViewModel()

        await viewModel.load()

        let today = calendar.startOfDay(for: now)
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))
        #expect(viewModel.sections.map(\.day) == [today, yesterday])
        #expect(viewModel.sections.first?.transactions.map(\.amount) == [31_000, 7_500, nil])
        #expect(viewModel.sections.last?.transactions.map(\.amount) == [50_000])
        #expect(viewModel.category(for: try #require(viewModel.sections.last?.transactions.first))?.name == "Transportation")
    }

    @Test func deleteRemoves() async throws {
        try await logSpending("You spent IDR 50,000.00 at Transportation.", hoursAgo: 26)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 1)
        let viewModel = makeViewModel()
        await viewModel.load()
        let todays = try #require(viewModel.sections.first?.transactions.first)

        await viewModel.delete(todays.id)

        #expect(viewModel.sections.count == 1)
        #expect(viewModel.sections.first?.transactions.map(\.amount) == [50_000])
        #expect(try await container.getTransactions(monthContaining: now).count == 1)
    }

    @Test func followsCurrentMonthWhenANewMonthBegins() async throws {
        let clock = TestClock(now)
        let viewModel = makeViewModel(clock: clock)
        let nextMonthDay = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 2, hour: 9)))

        clock.set(nextMonthDay)
        await viewModel.refresh()

        #expect(viewModel.month == calendar.dateInterval(of: .month, for: nextMonthDay)?.start)
        #expect(!viewModel.canGoToNextMonth)
    }

    @Test func stepsMonthsButNotIntoTheFuture() async throws {
        let viewModel = makeViewModel()
        let currentMonth = viewModel.month
        #expect(!viewModel.canGoToNextMonth)

        await viewModel.nextMonth()
        #expect(viewModel.month == currentMonth)

        await viewModel.previousMonth()
        #expect(viewModel.month < currentMonth)
        #expect(viewModel.canGoToNextMonth)
        #expect(viewModel.sections.isEmpty)
    }

    @Test func transactionsAdjustmentIsNotEditable() async throws {
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        _ = try await container.adjustWalletBalance(walletID: bca.id, actualBalance: 90_000)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 1)
        let viewModel = makeViewModel()

        await viewModel.load()

        let rows = viewModel.sections.flatMap(\.transactions)
        let adjustment = try #require(rows.first { $0.kind == .adjustment })
        let expense = try #require(rows.first { $0.kind == .expense })
        #expect(!viewModel.canEdit(adjustment))
        #expect(viewModel.canEdit(expense))
    }

    @Test func transactionsExposeWalletNames() async throws {
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 1)
        let viewModel = makeViewModel()

        await viewModel.load()

        #expect(viewModel.sections.first?.transactions.first?.walletID == bca.id)
        #expect(viewModel.walletsByID[bca.id]?.name == "BCA")
    }

    @Test func transactionsShowWithoutWalletsWhenWalletsFail() async throws {
        _ = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 1)
        let viewModel = makeViewModel(clock: TestClock(now), getWallets: GetWallets(wallets: FailingWalletRepository()))

        await viewModel.load()

        #expect(viewModel.sections.first?.transactions.map(\.amount) == [31_000])
        #expect(viewModel.walletsByID.isEmpty)
        #expect(viewModel.hasLoaded)
    }

    @Test func refusedDeleteRaisesTheAlert() async throws {
        let (_, loan) = try await addRepaidLoan()
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.moneyOwedNames[try #require(loan.moneyOwedID)] == "Budi")
        #expect(!viewModel.isShowingDeleteRefusal)

        await viewModel.delete(loan.id)

        #expect(viewModel.isShowingDeleteRefusal)
        #expect(try await container.getTransactions(monthContaining: now).count == 2)
    }
}

//
//  AssetsAndDebtsViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct AssetsAndDebtsViewModelTests {
    // MARK: - Types

    /// A store that still reads its debt, but not the debt's payments.
    private struct UnreadablePaymentsRepository: DebtRepository {
        struct ReadFailure: Error {}

        let stored: Debt

        func all() async throws -> [Debt] { [stored] }
        func debt(id: UUID) async throws -> Debt? { stored }
        func payments(debtID: UUID) async throws -> [DebtPayment] { throw ReadFailure() }
        func save(_ debt: Debt) async throws {}
        func save(_ debt: Debt, adding payment: DebtPayment) async throws {}
        func save(_ debt: Debt, removingPayment id: UUID) async throws {}
        func delete(id: UUID) async throws {}
    }

    // MARK: - Fixtures

    private let container: AppContainer
    private let clock: TestClock

    init() throws {
        let testClock = TestClock(Date(timeIntervalSince1970: 1_797_000_000))
        clock = testClock
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(
            store: try OutfloStore.makeContainer(inMemory: true),
            defaults: defaults,
            calendar: Calendar(identifier: .gregorian),
            now: { testClock.now }
        )
    }

    private func makeViewModel(getDebts: GetDebts? = nil, getDebtPayments: GetDebtPayments? = nil) -> AssetsAndDebtsViewModel {
        AssetsAndDebtsViewModel(
            getDebts: getDebts ?? container.getDebts,
            getDebtPayments: getDebtPayments ?? container.getDebtPayments,
            deleteDebt: container.deleteDebt,
            settingsStore: container.makeSettingsStore(),
            changes: StoreChangeSignal(center: NotificationCenter()),
            calendar: container.calendar,
            now: container.now
        )
    }

    private func addDebt(_ name: String, remaining: Decimal, repeatsMonthly: Bool = false) async throws -> Debt {
        try await container.addDebt(DebtDraft(
            name: name,
            remainingAmount: remaining,
            dueDate: clock.now,
            repeatsMonthly: repeatsMonthly,
            monthlyInstallment: nil
        ))
    }

    // MARK: - Tests

    @Test func loadFillsTheOverview() async throws {
        _ = try await addDebt("SPayLater", remaining: 700_000)
        _ = try await addDebt("Bank", remaining: 300_000)
        let viewModel = makeViewModel()
        #expect(!viewModel.hasLoaded)

        await viewModel.load()

        #expect(viewModel.hasLoaded)
        #expect(viewModel.overview.active.map(\.name) == ["Bank", "SPayLater"])
        #expect(viewModel.overview.total == 1_000_000)
    }

    @Test func deleteRemovesTheDebt() async throws {
        let debt = try await addDebt("SPayLater", remaining: 700_000)
        let viewModel = makeViewModel()
        await viewModel.load()

        await viewModel.delete(debt.id)

        #expect(viewModel.overview.isEmpty)
        #expect(try await container.getDebts().isEmpty)
    }

    @Test func currentDebtIsTheStoredOne() async throws {
        let debt = try await addDebt("SPayLater", remaining: 700_000)
        let viewModel = makeViewModel()
        await viewModel.load()
        try await container.recordDebtPayment(id: debt.id, amount: 200_000)

        #expect(await viewModel.currentDebt(debt.id)?.remainingAmount == 500_000)
        #expect(await viewModel.currentDebt(UUID()) == nil)
    }

    @Test func currentDebtComesWithItsPayments() async throws {
        let debt = try await addDebt("SPayLater", remaining: 700_000, repeatsMonthly: true)
        let viewModel = makeViewModel()
        await viewModel.load()
        let paid = try await container.recordDebtPayment(id: debt.id, amount: 200_000)

        let current = try #require(await viewModel.currentDebtWithPayments(debt.id))

        #expect(current.debt == paid)
        #expect(current.payments.map(\.amount) == [200_000])
        #expect(await viewModel.currentDebtWithPayments(UUID()) == nil)
    }

    /// The form would otherwise claim that nothing was ever paid.
    @Test func unreadablePaymentsAreNotAnEmptyHistory() async throws {
        let debt = try await addDebt("SPayLater", remaining: 700_000, repeatsMonthly: true)
        let repository = UnreadablePaymentsRepository(stored: debt)
        let viewModel = makeViewModel(
            getDebts: GetDebts(debts: repository, calendar: container.calendar),
            getDebtPayments: GetDebtPayments(debts: repository)
        )

        #expect(await viewModel.currentDebtWithPayments(debt.id) == nil)
    }

    @Test func todayFollowsTheClockAfterALoad() async {
        let viewModel = makeViewModel()
        #expect(viewModel.today == clock.now)

        let tomorrow = clock.now.addingTimeInterval(86_400)
        clock.set(tomorrow)
        await viewModel.load()

        #expect(viewModel.today == tomorrow)
    }

    @Test func amountVisibilityIsSharedWithWallets() {
        let store = container.makeSettingsStore()
        let debts = container.makeAssetsAndDebtsViewModel(settingsStore: store)
        let wallets = container.makeWalletsViewModel(settingsStore: store)
        #expect(!debts.hidesAmounts)

        debts.toggleAmountVisibility()
        #expect(debts.hidesAmounts && wallets.hidesAmounts)
        #expect(container.makeSettingsStore().settings.hidesAmounts)

        wallets.toggleAmountVisibility()
        #expect(!debts.hidesAmounts)
    }
}

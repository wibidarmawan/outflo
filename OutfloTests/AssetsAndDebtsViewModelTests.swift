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

    /// A store of money owed that can't be read.
    private struct UnreadableMoneyOwedRepository: MoneyOwedRepository {
        struct ReadFailure: Error {}

        func all() async throws -> [MoneyOwed] { throw ReadFailure() }
        func moneyOwed(id: UUID) async throws -> MoneyOwed? { throw ReadFailure() }
        func save(_ moneyOwed: MoneyOwed) async throws {}
        func save(_ transaction: Domain.Transaction, with moneyOwed: MoneyOwed) async throws {}
        func delete(id: UUID) async throws {}
    }

    /// A store of money owed that stops being readable once `failReads()` is called.
    private actor FailingLaterMoneyOwedRepository: MoneyOwedRepository {
        struct ReadFailure: Error {}

        private let stored: MoneyOwed
        private var failsReads = false

        init(stored: MoneyOwed) {
            self.stored = stored
        }

        func failReads() {
            failsReads = true
        }

        func all() throws -> [MoneyOwed] {
            guard !failsReads else {
                throw ReadFailure()
            }
            return [stored]
        }

        func moneyOwed(id: UUID) -> MoneyOwed? { stored }
        func save(_ moneyOwed: MoneyOwed) {}
        func save(_ transaction: Domain.Transaction, with moneyOwed: MoneyOwed) {}
        func delete(id: UUID) {}
    }

    // MARK: - Fixtures

    private let container: AppContainer
    private let clock: TestClock
    private let transactions: SwiftDataTransactionRepository

    init() throws {
        let testClock = TestClock(Date(timeIntervalSince1970: 1_797_000_000))
        clock = testClock
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let store = try OutfloStore.makeContainer(inMemory: true)
        transactions = SwiftDataTransactionRepository(modelContainer: store)
        container = AppContainer(
            store: store,
            defaults: defaults,
            calendar: Calendar(identifier: .gregorian),
            now: { testClock.now }
        )
    }

    private func makeViewModel(
        getDebts: GetDebts? = nil,
        getDebtPayments: GetDebtPayments? = nil,
        getMoneyOwed: GetMoneyOwed? = nil
    ) -> AssetsAndDebtsViewModel {
        AssetsAndDebtsViewModel(
            getDebts: getDebts ?? container.getDebts,
            getDebtPayments: getDebtPayments ?? container.getDebtPayments,
            deleteDebt: container.deleteDebt,
            getMoneyOwed: getMoneyOwed ?? container.getMoneyOwed,
            deleteMoneyOwed: container.deleteMoneyOwed,
            getFixedAssets: container.getFixedAssets,
            deleteFixedAsset: container.deleteFixedAsset,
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

    private func addMoneyOwed(_ name: String, remaining: Decimal) async throws -> MoneyOwed {
        try await container.addMoneyOwed(MoneyOwedDraft(name: name, remainingAmount: remaining, dueDate: nil))
    }

    private func addFixedAsset(_ name: String, value: Decimal) async throws -> FixedAsset {
        try await container.addFixedAsset(
            FixedAssetDraft(name: name, value: value, valueDate: clock.now, purchasePrice: nil)
        )
    }

    // MARK: - Tests

    @Test func loadFillsEveryType() async throws {
        _ = try await addDebt("SPayLater", remaining: 700_000)
        _ = try await addDebt("Bank", remaining: 300_000)
        _ = try await addMoneyOwed("Budi", remaining: 500_000)
        _ = try await addFixedAsset("Laptop", value: 9_000_000)
        _ = try await addFixedAsset("Motor", value: 15_000_000)
        let viewModel = makeViewModel()
        #expect(!viewModel.hasLoaded)

        await viewModel.load()

        #expect(viewModel.hasLoaded)
        #expect(viewModel.content.debts.active.map(\.name) == ["Bank", "SPayLater"])
        #expect(viewModel.content.debts.total == 1_000_000)
        #expect(viewModel.content.moneyOwed.active.map(\.name) == ["Budi"])
        #expect(viewModel.content.moneyOwed.total == 500_000)
        #expect(viewModel.content.fixedAssets.assets.map(\.name) == ["Motor", "Laptop"])
        #expect(viewModel.content.fixedAssets.total == 24_000_000)
    }

    /// The list would otherwise show an empty row for a type that couldn't be read.
    @Test func nothingLoadsUntilEveryTypeIsRead() async throws {
        _ = try await addDebt("Bank", remaining: 300_000)
        let viewModel = makeViewModel(
            getMoneyOwed: GetMoneyOwed(
                moneyOwed: UnreadableMoneyOwedRepository(),
                transactions: transactions,
                calendar: container.calendar
            )
        )

        await viewModel.load()

        #expect(!viewModel.hasLoaded)
        #expect(viewModel.content.isEmpty)
    }

    @Test func deletingOneTypeLeavesTheOthers() async throws {
        let debt = try await addDebt("SPayLater", remaining: 700_000)
        let moneyOwed = try await addMoneyOwed("Budi", remaining: 500_000)
        let fixedAsset = try await addFixedAsset("Motor", value: 15_000_000)
        let laptop = try await addFixedAsset("Laptop", value: 9_000_000)
        let viewModel = makeViewModel()
        await viewModel.load()

        await viewModel.delete(.fixedAsset(laptop))
        #expect(viewModel.content.debts.active == [debt])
        #expect(viewModel.content.moneyOwed.active == [moneyOwed])
        #expect(viewModel.content.fixedAssets.assets == [fixedAsset])

        await viewModel.delete(.debt(debt))
        #expect(viewModel.content.debts.isEmpty)
        #expect(viewModel.content.moneyOwed.active == [moneyOwed])
        #expect(!viewModel.content.isEmpty)
        #expect(try await container.getDebts().isEmpty)

        await viewModel.delete(.moneyOwed(moneyOwed))
        #expect(viewModel.content.moneyOwed.isEmpty)
        #expect(!viewModel.content.isEmpty)
        #expect(try await container.getMoneyOwed().isEmpty)

        await viewModel.delete(.fixedAsset(fixedAsset))
        #expect(viewModel.content.isEmpty)
        #expect(try await container.getFixedAssets().isEmpty)
    }

    @Test func currentMoneyOwedIsTheStoredOne() async throws {
        let moneyOwed = try await addMoneyOwed("Budi", remaining: 500_000)
        let viewModel = makeViewModel()
        await viewModel.load()
        try await container.recordMoneyReceived(id: moneyOwed.id, amount: 500_000)

        #expect(await viewModel.currentMoneyOwed(moneyOwed.id)?.isSettled == true)
        #expect(await viewModel.currentMoneyOwed(UUID()) == nil)
    }

    /// Saving a form filled with an old amount would take back a receipt.
    @Test func moneyOwedThatCanNotBeReadAgainIsNotCurrent() async throws {
        let moneyOwed = try await addMoneyOwed("Budi", remaining: 500_000)
        let repository = FailingLaterMoneyOwedRepository(stored: moneyOwed)
        let viewModel = makeViewModel(getMoneyOwed: GetMoneyOwed(
            moneyOwed: repository,
            transactions: transactions,
            calendar: container.calendar
        ))
        #expect(await viewModel.currentMoneyOwed(moneyOwed.id) == moneyOwed)

        await repository.failReads()

        #expect(await viewModel.currentMoneyOwed(moneyOwed.id) == nil)
        #expect(viewModel.content.moneyOwed.active == [moneyOwed])
    }

    @Test func currentFixedAssetIsTheStoredOne() async throws {
        let fixedAsset = try await addFixedAsset("Motor", value: 15_000_000)
        let viewModel = makeViewModel()
        await viewModel.load()
        let updated = try await container.updateFixedAsset(
            id: fixedAsset.id,
            draft: FixedAssetDraft(name: "Motor", value: 14_500_000, valueDate: clock.now, purchasePrice: nil)
        )

        #expect(await viewModel.currentFixedAsset(fixedAsset.id) == updated)
        #expect(await viewModel.currentFixedAsset(UUID()) == nil)
    }

    /// Saving a form filled with an old value would bring that value back. One unreadable type is enough to stop the reload.
    @Test func fixedAssetIsNotCurrentWhenTheReloadFails() async throws {
        let fixedAsset = try await addFixedAsset("Motor", value: 15_000_000)
        let moneyOwed = MoneyOwed(name: "Budi", remainingAmount: 500_000, createdAt: clock.now)
        let repository = FailingLaterMoneyOwedRepository(stored: moneyOwed)
        let viewModel = makeViewModel(getMoneyOwed: GetMoneyOwed(
            moneyOwed: repository,
            transactions: transactions,
            calendar: container.calendar
        ))
        #expect(await viewModel.currentFixedAsset(fixedAsset.id) == fixedAsset)

        await repository.failReads()

        #expect(await viewModel.currentFixedAsset(fixedAsset.id) == nil)
        #expect(viewModel.content.fixedAssets.assets == [fixedAsset])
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

//
//  MoneyOwedTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct MoneyOwedTests {
    // MARK: - Fixtures

    private let calendar = TransactionFixtures.jakartaCalendar

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        TransactionFixtures.jakarta(year, month, day, hour)
    }

    private func make(
        name: String = "Budi",
        remaining: Decimal = 500_000,
        due: Date? = nil,
        createdAt: Date = TransactionFixtures.referenceDate
    ) -> MoneyOwed {
        MoneyOwed(name: name, remainingAmount: remaining, dueDate: due, createdAt: createdAt)
    }

    private func makeDraft(name: String = "Budi", remaining: Decimal = 500_000, due: Date? = nil) -> MoneyOwedDraft {
        MoneyOwedDraft(name: name, remainingAmount: remaining, dueDate: due)
    }

    private func add(_ repository: FakeMoneyOwedRepository) -> AddMoneyOwed {
        AddMoneyOwed(moneyOwed: repository, calendar: calendar, now: { TransactionFixtures.referenceDate })
    }

    private func update(_ repository: FakeMoneyOwedRepository) -> UpdateMoneyOwed {
        UpdateMoneyOwed(moneyOwed: repository, transactions: FakeTransactionRepository(), calendar: calendar)
    }

    private func overview(_ repository: FakeMoneyOwedRepository) async throws -> MoneyOwedOverview {
        try await GetMoneyOwed(moneyOwed: repository, transactions: FakeTransactionRepository(), calendar: calendar)()
    }

    // MARK: - Overview

    @Test func overviewPutsDatedFirst() async throws {
        let late = make(name: "Zaki", remaining: 100_000, due: date(2026, 12, 22))
        // Noon in Bali is an hour before noon in Jakarta, but both are the same day.
        let sameDayB = make(name: "citra", remaining: 200_000, due: date(2027, 1, 10, hour: 11))
        let sameDayA = make(name: "Budi", remaining: 300_000, due: date(2027, 1, 10))
        let undatedB = make(name: "sari", remaining: 400_000)
        let undatedA = make(name: "Andi", remaining: 500_000)
        let settledUndated = make(name: "Ayu", remaining: 0)
        let settledOld = make(name: "Eko", remaining: 0, due: date(2026, 10, 1))
        let settledNew = make(name: "Rina", remaining: 0, due: date(2026, 11, 30))

        let result = try await overview(FakeMoneyOwedRepository(
            [undatedB, settledUndated, sameDayB, settledOld, undatedA, late, settledNew, sameDayA]
        ))

        #expect(result.active.map(\.name) == ["Zaki", "Budi", "citra", "Andi", "sari"])
        #expect(result.settled.map(\.name) == ["Rina", "Eko", "Ayu"])
        #expect(result.total == 1_500_000)
        #expect(!result.isEmpty)
    }

    /// Two loans to the same person, with and without a date.
    @Test(arguments: [true, false])
    func twinsKeepTheOrderTheyWereAddedIn(_ hasDate: Bool) async throws {
        let due = hasDate ? date(2027, 1, 10) : nil
        let first = make(due: due, createdAt: date(2026, 12, 1))
        let second = make(due: due, createdAt: date(2026, 12, 2))

        for stored in [[first, second], [second, first]] {
            #expect(try await overview(FakeMoneyOwedRepository(stored)).active.map(\.id) == [first.id, second.id])
        }
    }

    @Test func overviewIsEmptyOnlyWithoutAnything() async throws {
        let nothing = try await overview(FakeMoneyOwedRepository())
        #expect(nothing == .empty)
        #expect(nothing.isEmpty)
        #expect(try await !overview(FakeMoneyOwedRepository([make(remaining: 0)])).isEmpty)
    }

    // MARK: - Overdue

    @Test func withoutADateIsNeverOverdue() {
        #expect(!make().isOverdue(at: .distantFuture, calendar: calendar))
    }

    @Test func overdueStartsTheDayAfter() {
        let dated = make(due: date(2026, 12, 25))
        #expect(!dated.isOverdue(at: date(2026, 12, 25, hour: 23), calendar: calendar))
        #expect(dated.isOverdue(at: date(2026, 12, 26, hour: 0), calendar: calendar))
        #expect(!make(remaining: 0, due: date(2026, 12, 25)).isOverdue(at: date(2027, 1, 1), calendar: calendar))
    }

    // MARK: - Receiving

    @Test func receivingPartKeepsTheDate() throws {
        let stored = make(due: date(2026, 12, 22))

        let left = try stored.receiving(200_000)
        #expect(left.remainingAmount == 300_000)
        #expect(left.dueDate == stored.dueDate)
        #expect(!left.isSettled)

        let settled = try left.receiving(300_000)
        #expect(settled.isSettled)
        #expect(settled.dueDate == stored.dueDate)
    }

    @Test(arguments: [Decimal(0), -1, 500_001])
    func invalidReceiptsThrow(_ amount: Decimal) async {
        let stored = make()
        let repository = FakeMoneyOwedRepository([stored])
        #expect(throws: DomainError.invalidAmount) { try stored.receiving(amount) }
        await #expect(throws: DomainError.invalidAmount) {
            try await RecordMoneyReceived(moneyOwed: repository, transactions: FakeTransactionRepository())(id: stored.id, amount: amount)
        }
        #expect(await repository.all() == [stored])
    }

    @Test func receiptIsStored() async throws {
        let stored = make()
        let repository = FakeMoneyOwedRepository([stored])

        let left = try await RecordMoneyReceived(moneyOwed: repository, transactions: FakeTransactionRepository())(id: stored.id, amount: 200_000)

        #expect(left.remainingAmount == 300_000)
        #expect(await repository.all() == [left])
        await #expect(throws: DomainError.notFound) {
            try await RecordMoneyReceived(moneyOwed: repository, transactions: FakeTransactionRepository())(id: UUID(), amount: 1)
        }
    }

    // MARK: - Add

    @Test func addStoresATrimmedNameAndNoon() async throws {
        let repository = FakeMoneyOwedRepository()

        let dated = try await add(repository)(makeDraft(name: "  Budi ", due: date(2026, 1, 31, hour: 21)))
        let undated = try await add(repository)(makeDraft(name: "Sari\n"))

        #expect(dated.name == "Budi")
        #expect(dated.remainingAmount == 500_000)
        // A date that has passed is accepted.
        #expect(dated.dueDate == date(2026, 1, 31))
        #expect(dated.createdAt == TransactionFixtures.referenceDate)
        #expect(undated.name == "Sari")
        #expect(undated.dueDate == nil)
        #expect(await repository.all() == [dated, undated])
    }

    @Test func addRejectsBadDrafts() async throws {
        let repository = FakeMoneyOwedRepository()

        await #expect(throws: DomainError.missingName) {
            try await add(repository)(makeDraft(name: " \n"))
        }
        for amount in [Decimal(0), -1] {
            await #expect(throws: DomainError.invalidAmount) {
                try await add(repository)(makeDraft(remaining: amount))
            }
        }
        #expect(await repository.all().isEmpty)
    }

    // MARK: - Update

    @Test func updateCanRemoveTheDate() async throws {
        let stored = make(due: date(2027, 1, 10))
        let repository = FakeMoneyOwedRepository([stored])

        let undated = try await update(repository)(id: stored.id, draft: makeDraft(name: " Budi S. "))
        #expect(undated.dueDate == nil)
        #expect(undated.name == "Budi S.")
        #expect(undated.createdAt == stored.createdAt)

        let datedAgain = try await update(repository)(id: stored.id, draft: makeDraft(due: date(2027, 2, 1, hour: 23)))
        #expect(datedAgain.dueDate == date(2027, 2, 1))
        #expect(await repository.all() == [datedAgain])
    }

    @Test func updateToZeroSettlesAndBackReopens() async throws {
        let stored = make()
        let repository = FakeMoneyOwedRepository([stored])

        #expect(try await update(repository)(id: stored.id, draft: makeDraft(remaining: 0)).isSettled)
        #expect(try await overview(repository).settled.map(\.id) == [stored.id])

        _ = try await update(repository)(id: stored.id, draft: makeDraft(remaining: 100_000))
        #expect(try await overview(repository).active.map(\.id) == [stored.id])
        #expect(try await overview(repository).total == 100_000)
    }

    @Test func updateRejectsBadDraftsAndUnknownItems() async throws {
        let stored = make()
        let repository = FakeMoneyOwedRepository([stored])

        await #expect(throws: DomainError.missingName) {
            try await update(repository)(id: stored.id, draft: makeDraft(name: ""))
        }
        await #expect(throws: DomainError.invalidAmount) {
            try await update(repository)(id: stored.id, draft: makeDraft(remaining: -1))
        }
        await #expect(throws: DomainError.notFound) {
            try await update(repository)(id: UUID(), draft: makeDraft())
        }
        #expect(await repository.all() == [stored])
    }

    // MARK: - Delete

    @Test func deleteRemovesOnlyThatItem() async throws {
        let stored = make()
        let other = make(name: "Sari")
        let repository = FakeMoneyOwedRepository([stored, other])

        try await DeleteMoneyOwed(moneyOwed: repository)(id: stored.id)
        try await DeleteMoneyOwed(moneyOwed: repository)(id: UUID())

        #expect(await repository.all() == [other])
    }

    // MARK: - Everything else

    @Test func moneyOwedLeavesEverythingElseAlone() async throws {
        let wallet = Wallet(
            name: "BCA",
            type: .bank,
            colorKey: .blue,
            symbolName: "building.columns.fill",
            openingBalance: 5_000_000,
            balanceStartDate: date(2026, 12, 1)
        )
        let spending = TransactionFixtures.make(amount: 75_000, date: date(2026, 12, 10), walletID: wallet.id)
        let transactions = FakeTransactionRepository([spending])
        let getBalances = GetWalletBalances(wallets: FakeWalletRepository([wallet]), transactions: transactions)
        let today = date(2026, 12, 25)
        let getSummary = GetMonthlySummary(
            transactions: transactions,
            categories: FakeCategoryRepository(),
            calendar: calendar,
            now: { today }
        )
        let debt = Debt(
            name: "Bank",
            remainingAmount: 1_000_000,
            dueDate: today,
            dueDay: 25,
            repeatsMonthly: false,
            createdAt: today
        )
        let getDebts = GetDebts(debts: FakeDebtRepository([debt]), calendar: calendar)
        let balancesBefore = try await getBalances()
        let summaryBefore = try await getSummary(monthContaining: today, kind: .expense)
        let debtsBefore = try await getDebts()

        let repository = FakeMoneyOwedRepository()
        let added = try await add(repository)(makeDraft(due: today))
        _ = try await RecordMoneyReceived(moneyOwed: repository, transactions: FakeTransactionRepository())(id: added.id, amount: 100_000)

        #expect(try await getBalances() == balancesBefore)
        #expect(try await getSummary(monthContaining: today, kind: .expense) == summaryBefore)
        #expect(try await getDebts() == debtsBefore)
    }
}

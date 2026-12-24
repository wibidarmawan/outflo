//
//  DebtUseCaseTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct DebtUseCaseTests {
    // MARK: - Fixtures

    private let calendar = TransactionFixtures.jakartaCalendar

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        TransactionFixtures.jakarta(year, month, day, hour)
    }

    private func makeDebt(
        name: String = "SPayLater",
        remaining: Decimal = 1_000_000,
        due: Date? = nil,
        dueDay: Int? = nil,
        repeatsMonthly: Bool = true,
        installment: Decimal? = nil,
        createdAt: Date = TransactionFixtures.referenceDate
    ) -> Debt {
        let dueDate = due ?? date(2027, 1, 5)
        return Debt(
            name: name,
            remainingAmount: remaining,
            dueDate: dueDate,
            dueDay: dueDay ?? calendar.component(.day, from: dueDate),
            repeatsMonthly: repeatsMonthly,
            monthlyInstallment: installment,
            createdAt: createdAt
        )
    }

    private func makeDraft(
        name: String = "SPayLater",
        remaining: Decimal = 700_000,
        due: Date? = nil,
        repeatsMonthly: Bool = true,
        installment: Decimal? = nil
    ) -> DebtDraft {
        DebtDraft(
            name: name,
            remainingAmount: remaining,
            dueDate: due ?? date(2027, 1, 5),
            repeatsMonthly: repeatsMonthly,
            monthlyInstallment: installment
        )
    }

    private func add(_ repository: FakeDebtRepository) -> AddDebt {
        AddDebt(debts: repository, calendar: calendar, now: { TransactionFixtures.referenceDate })
    }

    private func update(_ repository: FakeDebtRepository) -> UpdateDebt {
        UpdateDebt(debts: repository, calendar: calendar)
    }

    // MARK: - Overview

    @Test func overviewSortsByDueDateThenName() async throws {
        let late = makeDebt(name: "Kartu Toko", remaining: 300_000, due: date(2026, 12, 20))
        let sameDayB = makeDebt(name: "bank", remaining: 200_000, due: date(2027, 1, 5))
        let sameDayA = makeDebt(name: "Arisan", remaining: 100_000, due: date(2027, 1, 5))
        let paidOld = makeDebt(name: "Koperasi", remaining: 0, due: date(2026, 10, 1))
        let paidNewB = makeDebt(name: "Laptop", remaining: 0, due: date(2026, 11, 15))
        let paidNewA = makeDebt(name: "kamera", remaining: 0, due: date(2026, 11, 15))
        let repository = FakeDebtRepository([paidOld, sameDayB, paidNewB, late, sameDayA, paidNewA])

        let overview = try await GetDebts(debts: repository, calendar: calendar)()

        #expect(overview.active.map(\.name) == ["Kartu Toko", "Arisan", "bank"])
        #expect(overview.paidOff.map(\.name) == ["kamera", "Laptop", "Koperasi"])
        #expect(overview.total == 600_000)
        #expect(!overview.isEmpty)
    }

    @Test func twinsKeepTheOrderTheyWereAddedIn() async throws {
        let first = makeDebt(createdAt: date(2026, 12, 1))
        let second = makeDebt(createdAt: date(2026, 12, 2))

        for stored in [[first, second], [second, first]] {
            let overview = try await GetDebts(debts: FakeDebtRepository(stored), calendar: calendar)()
            #expect(overview.active.map(\.id) == [first.id, second.id])
        }
    }

    /// Noon in Bali is an hour before noon in Jakarta, but both are the same due day.
    @Test func sameDaySortsByNameAcrossTimeZones() async throws {
        let bali = makeDebt(name: "Zeta", due: date(2027, 1, 5, hour: 11))
        let jakarta = makeDebt(name: "Arisan", due: date(2027, 1, 5, hour: 12))

        let overview = try await GetDebts(debts: FakeDebtRepository([bali, jakarta]), calendar: calendar)()

        #expect(overview.active.map(\.name) == ["Arisan", "Zeta"])
    }

    @Test func overviewIsEmptyWithoutDebts() async throws {
        let overview = try await GetDebts(debts: FakeDebtRepository(), calendar: calendar)()
        #expect(overview == .empty)
        #expect(overview.isEmpty)
    }

    // MARK: - Add

    @Test func addStoresATrimmedNameAndNoon() async throws {
        let repository = FakeDebtRepository()

        let debt = try await add(repository)(makeDraft(name: "  SPayLater ", due: date(2027, 1, 31, hour: 21), installment: 250_000))

        #expect(debt.name == "SPayLater")
        #expect(debt.remainingAmount == 700_000)
        #expect(debt.dueDate == date(2027, 1, 31))
        #expect(debt.dueDay == 31)
        #expect(debt.repeatsMonthly)
        #expect(debt.monthlyInstallment == 250_000)
        #expect(debt.createdAt == TransactionFixtures.referenceDate)
        #expect(await repository.all() == [debt])
    }

    @Test func addRejectsBadDrafts() async throws {
        let repository = FakeDebtRepository()

        await #expect(throws: DomainError.missingName) {
            try await add(repository)(makeDraft(name: " \n"))
        }
        for amount in [Decimal(0), -1] {
            await #expect(throws: DomainError.invalidAmount) {
                try await add(repository)(makeDraft(remaining: amount))
            }
            await #expect(throws: DomainError.invalidAmount) {
                try await add(repository)(makeDraft(installment: amount))
            }
        }
        #expect(await repository.all().isEmpty)
    }

    @Test func addAcceptsAPastDueDate() async throws {
        let debt = try await add(FakeDebtRepository())(makeDraft(due: date(2026, 12, 1)))
        #expect(debt.isOverdue(at: date(2026, 12, 24), calendar: calendar))
    }

    @Test func oneTimeDebtDropsItsInstallment() async throws {
        let repository = FakeDebtRepository()

        let added = try await add(repository)(makeDraft(repeatsMonthly: false, installment: 100_000))
        #expect(added.monthlyInstallment == nil)

        let monthly = try await update(repository)(id: added.id, draft: makeDraft(installment: 100_000))
        #expect(monthly.monthlyInstallment == 100_000)
        let once = try await update(repository)(id: added.id, draft: makeDraft(repeatsMonthly: false, installment: 100_000))
        #expect(once.monthlyInstallment == nil)
    }

    // MARK: - Update

    @Test func updateToZeroPaysOffAndBackReopens() async throws {
        let debt = makeDebt()
        let repository = FakeDebtRepository([debt])

        _ = try await update(repository)(id: debt.id, draft: makeDraft(remaining: 0))
        #expect(try await GetDebts(debts: repository, calendar: calendar)().paidOff.map(\.id) == [debt.id])

        _ = try await update(repository)(id: debt.id, draft: makeDraft(remaining: 500_000))
        let overview = try await GetDebts(debts: repository, calendar: calendar)()
        #expect(overview.active.map(\.id) == [debt.id])
        #expect(overview.total == 500_000)
    }

    @Test func renamingKeepsTheChosenDay() async throws {
        let debt = makeDebt(due: date(2027, 2, 28), dueDay: 31)
        let repository = FakeDebtRepository([debt])

        let renamed = try await update(repository)(id: debt.id, draft: makeDraft(name: "Bank", due: date(2027, 2, 28, hour: 8)))
        #expect(renamed.name == "Bank")
        #expect(renamed.dueDay == 31)
        #expect(renamed.dueDate == debt.dueDate)
        #expect(renamed.createdAt == debt.createdAt)

        let moved = try await update(repository)(id: debt.id, draft: makeDraft(due: date(2027, 3, 5, hour: 8)))
        #expect(moved.dueDay == 5)
        #expect(moved.dueDate == date(2027, 3, 5))
        #expect(await repository.all() == [moved])
    }

    @Test func updateRejectsBadDraftsAndUnknownDebts() async throws {
        let debt = makeDebt()
        let repository = FakeDebtRepository([debt])

        await #expect(throws: DomainError.missingName) {
            try await update(repository)(id: debt.id, draft: makeDraft(name: ""))
        }
        await #expect(throws: DomainError.invalidAmount) {
            try await update(repository)(id: debt.id, draft: makeDraft(remaining: -1))
        }
        await #expect(throws: DomainError.notFound) {
            try await update(repository)(id: UUID(), draft: makeDraft())
        }
        #expect(await repository.all() == [debt])
    }

    // MARK: - Pay and delete

    @Test func paymentIsStored() async throws {
        let debt = makeDebt(due: date(2027, 1, 31))
        let repository = FakeDebtRepository([debt])
        let recordPayment = RecordDebtPayment(debts: repository, calendar: calendar)

        let paid = try await recordPayment(id: debt.id, amount: 400_000)

        #expect(paid.remainingAmount == 600_000)
        #expect(paid.dueDate == date(2027, 2, 28))
        #expect(await repository.all() == [paid])
        await #expect(throws: DomainError.invalidAmount) {
            try await recordPayment(id: debt.id, amount: 600_001)
        }
        await #expect(throws: DomainError.notFound) {
            try await recordPayment(id: UUID(), amount: 1)
        }
        #expect(await repository.all() == [paid])
    }

    @Test func deleteRemovesOnlyThatDebt() async throws {
        let debt = makeDebt()
        let other = makeDebt(name: "Bank")
        let repository = FakeDebtRepository([debt, other])
        let delete = DeleteDebt(debts: repository)

        try await delete(id: debt.id)
        try await delete(id: UUID())

        #expect(await repository.all() == [other])
    }

    // MARK: - Nothing else changes

    @Test func debtsLeaveBalancesAndSummaryAlone() async throws {
        let wallet = Wallet(
            name: "BCA",
            type: .bank,
            colorKey: .blue,
            symbolName: "building.columns.fill",
            openingBalance: 5_000_000,
            balanceStartDate: date(2026, 12, 1)
        )
        let spending = TransactionFixtures.make(amount: 75_000, date: date(2026, 12, 10), walletID: wallet.id)
        let wallets = FakeWalletRepository([wallet])
        let transactions = FakeTransactionRepository([spending])
        let getBalances = GetWalletBalances(wallets: wallets, transactions: transactions)
        let today = date(2026, 12, 24)
        let getSummary = GetMonthlySummary(
            transactions: transactions,
            categories: FakeCategoryRepository(),
            calendar: calendar,
            now: { today }
        )
        let balancesBefore = try await getBalances()
        let summaryBefore = try await getSummary(monthContaining: today, kind: .expense)

        let debts = FakeDebtRepository()
        let debt = try await add(debts)(makeDraft(due: today))
        _ = try await RecordDebtPayment(debts: debts, calendar: calendar)(id: debt.id, amount: 100_000)

        #expect(try await getBalances() == balancesBefore)
        #expect(try await getSummary(monthContaining: today, kind: .expense) == summaryBefore)
    }
}

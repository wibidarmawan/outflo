//
//  DebtPaymentViewModelTests.swift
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
@Suite struct DebtPaymentViewModelTests {
    // MARK: - Fixtures

    private let container: AppContainer
    private let calendar: Calendar
    private let now: Date

    init() throws {
        var jakarta = Calendar(identifier: .gregorian)
        jakarta.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        calendar = jakarta
        let fixedNow = try #require(jakarta.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 9)))
        now = fixedNow
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(
            store: try OutfloStore.makeContainer(inMemory: true),
            defaults: defaults,
            calendar: jakarta,
            now: { fixedNow }
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    /// A stored debt of 1,000,000, due 31 January 2027.
    private func storedDebt(installment: Decimal?, repeatsMonthly: Bool = true) async throws -> Debt {
        try await container.addDebt(DebtDraft(
            name: "Bank",
            remainingAmount: 1_000_000,
            dueDate: date(2027, 1, 31),
            repeatsMonthly: repeatsMonthly,
            monthlyInstallment: installment
        ))
    }

    // MARK: - Tests

    @Test func startsWithTheSuggestedPayment() async throws {
        let debt = try await storedDebt(installment: 400_000)
        let withInstallment = container.makeDebtPaymentViewModel(debt: debt, language: .indonesian)
        #expect(withInstallment.amountText == "400.000")
        #expect(withInstallment.canSave)

        let withoutInstallment = try await storedDebt(installment: nil)
        let without = container.makeDebtPaymentViewModel(debt: withoutInstallment, language: .indonesian)
        #expect(without.amountText.isEmpty)
        #expect(without.result == nil)
        #expect(!without.exceedsRemaining)
        #expect(!without.canSave)
    }

    @Test func resultShowsWhatIsLeftAndTheNextDate() async throws {
        let payment = container.makeDebtPaymentViewModel(debt: try await storedDebt(installment: 400_000), language: .english)
        #expect(payment.result?.remainingAmount == 600_000)
        #expect(try payment.result?.dueDate == date(2027, 2, 28))

        payment.amountText = "1,000,000"
        #expect(payment.result?.isPaidOff == true)
        #expect(payment.canSave)
    }

    @Test func tooMuchCanNotBeSaved() async throws {
        let payment = container.makeDebtPaymentViewModel(debt: try await storedDebt(installment: nil), language: .english)
        payment.amountText = "1,000,001"
        #expect(payment.exceedsRemaining)
        #expect(payment.result == nil)
        #expect(!payment.canSave)
    }

    @Test func paymentDateStartsTodayAndIsStored() async throws {
        let debt = try await storedDebt(installment: 400_000)
        let payment = container.makeDebtPaymentViewModel(debt: debt, language: .english)
        #expect(payment.recordsHistory)
        #expect(payment.paidAt == now)
        #expect(payment.latestPaidAt == now)

        payment.paidAt = try date(2026, 12, 20)
        #expect(try await payment.save())

        let stored = try await container.getDebtPayments(debtID: debt.id)
        #expect(try stored.map(\.paidAt) == [date(2026, 12, 20)])
        #expect(try stored.map(\.dueDate) == [date(2027, 1, 31)])
    }

    @Test func oneTimeDebtRecordsNoHistory() async throws {
        let debt = try await storedDebt(installment: nil, repeatsMonthly: false)
        let payment = container.makeDebtPaymentViewModel(debt: debt, language: .english)
        #expect(!payment.recordsHistory)

        #expect(try await payment.save())

        #expect(try await container.getDebtPayments(debtID: debt.id).isEmpty)
    }

    @Test func savingTwiceRecordsOnePayment() async throws {
        let payment = container.makeDebtPaymentViewModel(debt: try await storedDebt(installment: 400_000), language: .english)

        async let first = payment.save()
        async let second = payment.save()
        let results = try await [first, second]
        // A third tap can land while the sheet is closing.
        let third = try await payment.save()

        #expect(results.count(where: { $0 }) == 1)
        #expect(!third)
        #expect(try await container.getDebts().total == 600_000)
        #expect(try await container.getDebtPayments(debtID: payment.debt.id).count == 1)
    }
}

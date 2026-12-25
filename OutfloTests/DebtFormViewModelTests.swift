//
//  DebtFormViewModelTests.swift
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
@Suite struct DebtFormViewModelTests {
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

    /// A stored monthly debt of 4,500,000 at 500,000 a month, due 20 January 2027.
    private func storedDebt(remaining: Decimal = 4_500_000) async throws -> Debt {
        let debt = try await container.addDebt(DebtDraft(
            name: "Pinjaman Bank",
            remainingAmount: 4_500_000,
            dueDate: date(2027, 1, 20),
            repeatsMonthly: true,
            monthlyInstallment: 500_000
        ))
        guard remaining != debt.remainingAmount else {
            return debt
        }
        return try await container.recordDebtPayment(id: debt.id, amount: debt.remainingAmount - remaining)
    }

    /// The debt after `amounts` were paid one after the other, with its payments, the last first.
    private func debtWithPayments(_ amounts: [Decimal]) async throws -> (debt: Debt, payments: [DebtPayment]) {
        var debt = try await storedDebt()
        for amount in amounts {
            debt = try await container.recordDebtPayment(id: debt.id, amount: amount)
        }
        return (debt, try await container.getDebtPayments(debtID: debt.id))
    }

    private func makeForm(_ stored: (debt: Debt, payments: [DebtPayment])) -> DebtFormViewModel {
        container.makeDebtFormViewModel(debt: stored.debt, payments: stored.payments, language: .english)
    }

    // MARK: - New debt

    @Test func newDebtNeedsANameAndAnAmount() async throws {
        let form = container.makeDebtFormViewModel(debt: nil, language: .english)
        #expect(!form.canSave)
        #expect(!form.canRecordPayment)
        #expect(try calendar.isDate(form.dueDate, inSameDayAs: date(2027, 1, 24)))

        form.name = "SPayLater"
        #expect(!form.canSave)
        form.amountText = "0"
        #expect(!form.canSave)
        form.amountText = "700,000"
        #expect(form.canSave)
        form.name = "  "
        #expect(!form.canSave)
        form.name = "SPayLater"

        #expect(try await form.save())

        let stored = try #require(try await container.getDebts().active.first)
        #expect(stored.name == "SPayLater")
        #expect(stored.remainingAmount == 700_000)
        #expect(try stored.dueDate == date(2027, 1, 24))
        #expect(!stored.repeatsMonthly)
    }

    @Test func misplacedSeparatorInTheInstallmentDisablesSave() {
        let form = container.makeDebtFormViewModel(debt: nil, language: .english)
        form.name = "Bank"
        form.amountText = "700,000"
        form.repeatsMonthly = true
        #expect(form.canSave)

        form.installmentText = "1,5"
        #expect(!form.canSave)
        form.installmentText = "0"
        #expect(!form.canSave)
        form.installmentText = "150,000"
        #expect(form.canSave)

        form.installmentText = "1,5"
        form.repeatsMonthly = false
        #expect(form.canSave)
    }

    @Test func savingTwiceStoresOneDebt() async throws {
        let form = container.makeDebtFormViewModel(debt: nil, language: .english)
        form.name = "Bank"
        form.amountText = "700,000"

        async let first = form.save()
        async let second = form.save()
        let results = try await [first, second]

        #expect(results.count(where: { $0 }) == 1)
        #expect(try await container.getDebts().active.count == 1)
    }

    // MARK: - Editing

    @Test func editingStartsFilledInAndUnchanged() async throws {
        let debt = try await storedDebt()
        let form = container.makeDebtFormViewModel(debt: debt, language: .indonesian)

        #expect(form.name == "Pinjaman Bank")
        #expect(form.amountText == "4.500.000")
        #expect(form.installmentText == "500.000")
        #expect(form.repeatsMonthly)
        #expect(!form.canSave)
        #expect(form.canRecordPayment)

        form.name = "Bank"
        #expect(form.canSave)
        #expect(!form.canRecordPayment)

        form.name = "Pinjaman Bank"
        form.dueDate = try date(2027, 1, 21)
        #expect(form.canSave)
        #expect(!form.canRecordPayment)

        form.dueDate = try date(2027, 1, 20).addingTimeInterval(3_600)
        #expect(!form.canSave)
        #expect(form.canRecordPayment)
    }

    @Test func invalidEditCanNeitherSaveNorRecordAPayment() async throws {
        let form = container.makeDebtFormViewModel(debt: try await storedDebt(), language: .indonesian)
        form.amountText = ""
        #expect(!form.canSave)
        #expect(!form.canRecordPayment)
    }

    @Test func zeroRemainingPaysTheDebtOff() async throws {
        let debt = try await storedDebt()
        let form = container.makeDebtFormViewModel(debt: debt, language: .indonesian)
        form.amountText = "0"
        #expect(form.canSave)

        #expect(try await form.save())

        #expect(try await container.getDebts().paidOff.map(\.id) == [debt.id])
    }

    @Test func paidOffDebtHasNoPayment() async throws {
        let form = container.makeDebtFormViewModel(debt: try await storedDebt(remaining: 0), language: .english)
        #expect(!form.canRecordPayment)
        #expect(!form.canSave)
    }

    @Test func paidOffDebtStartsEmptyAndCanBeRenamedOrReopened() async throws {
        let debt = try await storedDebt(remaining: 0)
        let renaming = container.makeDebtFormViewModel(debt: debt, language: .english)
        #expect(renaming.amountText.isEmpty)

        renaming.name = "Bank"
        #expect(try await renaming.save())
        let renamed = try #require(try await container.getDebts().paidOff.first)
        #expect(renamed.name == "Bank")

        let reopening = container.makeDebtFormViewModel(debt: renamed, language: .english)
        reopening.amountText = "500,000"
        #expect(try await reopening.save())
        #expect(try await container.getDebts().total == 500_000)
    }

    // MARK: - Payment history

    @Test func historyShowsTheLastThreeAndTheWholeTotal() async throws {
        let form = makeForm(try await debtWithPayments([100_000, 200_000, 300_000, 400_000]))

        #expect(form.payments.count == 4)
        #expect(form.recentPayments.map(\.amount) == [400_000, 300_000, 200_000])
        #expect(form.totalPaid == 1_000_000)
    }

    @Test func historyFollowsTheStoredDebt() async throws {
        let monthly = makeForm(try await debtWithPayments([]))
        #expect(monthly.showsHistory)
        monthly.repeatsMonthly = false
        #expect(monthly.showsHistory)

        var once = try await debtWithPayments([])
        once.debt.repeatsMonthly = false
        let oneTime = makeForm(once)
        #expect(!oneTime.showsHistory)
        oneTime.repeatsMonthly = true
        #expect(!oneTime.showsHistory)

        var switched = try await debtWithPayments([100_000])
        switched.debt.repeatsMonthly = false
        #expect(makeForm(switched).showsHistory)

        #expect(!container.makeDebtFormViewModel(debt: nil, language: .english).showsHistory)
    }

    @Test func undoNeedsAPaymentAndNoUnsavedChange() async throws {
        #expect(!makeForm(try await debtWithPayments([])).canUndoPayment)

        let form = makeForm(try await debtWithPayments([400_000]))
        #expect(form.canUndoPayment)
        form.name = "Bank"
        #expect(!form.canUndoPayment)
        form.name = "Pinjaman Bank"
        #expect(form.canUndoPayment)
    }

    @Test func undoResultIsTheDebtBeforeThePayment() async throws {
        let form = makeForm(try await debtWithPayments([400_000]))
        #expect(form.undoResult?.remainingAmount == 4_500_000)
        #expect(try form.undoResult?.dueDate == date(2027, 1, 20))
        #expect(makeForm(try await debtWithPayments([])).undoResult == nil)
    }

    @Test func undoReopensAPaidOffDebt() async throws {
        let form = makeForm(try await debtWithPayments([4_500_000]))
        #expect(form.canUndoPayment)

        #expect(try await form.undoLastPayment())

        #expect(try await container.getDebts().total == 4_500_000)
        #expect(try await container.getDebts().paidOff.isEmpty)
    }

    @Test func undoingTwiceRemovesOnePayment() async throws {
        let stored = try await debtWithPayments([100_000, 200_000])
        let form = makeForm(stored)

        async let first = form.undoLastPayment()
        async let second = form.undoLastPayment()
        let results = try await [first, second]
        // A third tap can land while the sheet is closing.
        let third = try await form.undoLastPayment()

        #expect(results.count(where: { $0 }) == 1)
        #expect(!third)
        #expect(try await container.getDebtPayments(debtID: stored.debt.id).map(\.amount) == [100_000])
        #expect(try await container.getDebts().total == 4_400_000)
    }

    // MARK: - Delete

    @Test func deleteRemovesTheDebt() async throws {
        let form = container.makeDebtFormViewModel(debt: try await storedDebt(), language: .english)

        try await form.delete()

        #expect(try await container.getDebts().isEmpty)
    }
}

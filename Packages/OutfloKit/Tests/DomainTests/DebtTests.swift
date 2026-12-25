//
//  DebtTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation
import Testing
@testable import Domain

/// Pins the due date, overdue and payment rules of one debt.
@Suite struct DebtTests {
    // MARK: - Fixtures

    private let calendar = TransactionFixtures.jakartaCalendar

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int) -> Date {
        TransactionFixtures.jakarta(year, month, day, hour)
    }

    /// 1,000,000 left, due 31 January 2027, monthly, 400,000 a month.
    private func make(
        remaining: Decimal = 1_000_000,
        due: Date? = nil,
        repeatsMonthly: Bool = true,
        installment: Decimal? = 400_000
    ) -> Debt {
        let dueDate = due ?? date(2027, 1, 31, hour: 12)
        return Debt(
            name: "SPayLater",
            remainingAmount: remaining,
            dueDate: dueDate,
            dueDay: calendar.component(.day, from: dueDate),
            repeatsMonthly: repeatsMonthly,
            monthlyInstallment: installment,
            createdAt: TransactionFixtures.referenceDate
        )
    }

    // MARK: - Payments

    @Test func monthlyPaymentsKeepTheChosenDay() throws {
        let first = try make().paying(400_000, calendar: calendar)
        #expect(first.remainingAmount == 600_000)
        #expect(first.dueDate == date(2027, 2, 28, hour: 12))
        let second = try first.paying(400_000, calendar: calendar)
        #expect(second.dueDate == date(2027, 3, 31, hour: 12))
        #expect(second.dueDay == 31)
    }

    @Test(arguments: [(2027, 12, 15, 2028, 1, 15), (2028, 1, 30, 2028, 2, 29)])
    func nextDueDateCrossesYearsAndLeapDays(
        _ year: Int, _ month: Int, _ day: Int, _ nextYear: Int, _ nextMonth: Int, _ nextDay: Int
    ) throws {
        let paid = try make(due: date(year, month, day, hour: 12)).paying(1, calendar: calendar)
        #expect(paid.dueDate == date(nextYear, nextMonth, nextDay, hour: 12))
    }

    @Test func payingEverythingKeepsTheDate() throws {
        let paid = try make().paying(1_000_000, calendar: calendar)
        #expect(paid.isPaidOff)
        #expect(paid.dueDate == make().dueDate)
    }

    @Test func partPaymentOfAOneTimeDebtKeepsTheDate() throws {
        let paid = try make(repeatsMonthly: false).paying(300_000, calendar: calendar)
        #expect(paid.remainingAmount == 700_000)
        #expect(paid.dueDate == make().dueDate)
    }

    @Test(arguments: [Decimal(0), -1, 1_000_001])
    func invalidPaymentsThrow(_ amount: Decimal) {
        #expect(throws: DomainError.invalidAmount) { try make().paying(amount, calendar: calendar) }
    }

    @Test func suggestedPayments() {
        #expect(make().suggestedPayment == 400_000)
        #expect(make(remaining: 150_000).suggestedPayment == 150_000)
        #expect(make(installment: nil).suggestedPayment == nil)
        #expect(make(repeatsMonthly: false, installment: nil).suggestedPayment == 1_000_000)
        #expect(make(remaining: 0).suggestedPayment == nil)
    }

    // MARK: - Undoing a payment

    /// The payment that took `amount` off `debt`.
    private func payment(on debt: Debt, amount: Decimal) throws -> DebtPayment {
        try DebtPayment(
            debtID: debt.id,
            amount: amount,
            paidAt: debt.dueDate,
            dueDate: debt.dueDate,
            nextDueDate: debt.paying(amount, calendar: calendar).dueDate,
            recordedAt: TransactionFixtures.referenceDate
        )
    }

    @Test func undoRestoresAmountAndDate() throws {
        let debt = make(due: date(2026, 12, 20, hour: 12))
        let paid = try debt.paying(400_000, calendar: calendar)
        #expect(try paid.undoing(payment(on: debt, amount: 400_000), calendar: calendar) == debt)
    }

    @Test func undoReopensAPaidOffDebt() throws {
        let debt = make(due: date(2026, 12, 20, hour: 12))
        let paid = try debt.paying(1_000_000, calendar: calendar)
        let undone = try paid.undoing(payment(on: debt, amount: 1_000_000), calendar: calendar)
        #expect(undone.remainingAmount == 1_000_000)
        #expect(undone.dueDate == debt.dueDate)
    }

    /// Choosing a date in the form also changes `dueDay`.
    @Test(arguments: [20, 25])
    func undoKeepsADateTheOwnerChose(_ dueDay: Int) throws {
        let debt = make(due: date(2026, 12, 20, hour: 12))
        var moved = try debt.paying(400_000, calendar: calendar)
        moved.dueDate = date(2027, 1, 25, hour: 12)
        moved.dueDay = dueDay
        let undone = try moved.undoing(payment(on: debt, amount: 400_000), calendar: calendar)
        #expect(undone.remainingAmount == 1_000_000)
        #expect(undone.dueDate == date(2027, 1, 25, hour: 12))
        #expect(undone.dueDay == dueDay)
    }

    @Test func undoOnTheThirtyFirst() throws {
        var debt = make(due: date(2027, 2, 28, hour: 12))
        debt.dueDay = 31
        let paid = try debt.paying(400_000, calendar: calendar)
        #expect(paid.dueDate == date(2027, 3, 31, hour: 12))
        let undone = try paid.undoing(payment(on: debt, amount: 400_000), calendar: calendar)
        #expect(undone.dueDate == date(2027, 2, 28, hour: 12))
        #expect(undone.dueDay == 31)
    }

    @Test func undoAfterSwitchingToOnce() throws {
        let debt = make(due: date(2026, 12, 20, hour: 12))
        var once = try debt.paying(400_000, calendar: calendar)
        once.repeatsMonthly = false
        let undone = try once.undoing(payment(on: debt, amount: 400_000), calendar: calendar)
        #expect(undone.remainingAmount == 1_000_000)
        #expect(undone.dueDate == debt.dueDate)
    }

    /// The date still comes from the payment, also when the owner has set what is left to 0 since.
    @Test func undoAfterEditingToZero() throws {
        let debt = make(due: date(2026, 12, 20, hour: 12))
        var cleared = try debt.paying(400_000, calendar: calendar)
        cleared.remainingAmount = 0
        let undone = try cleared.undoing(payment(on: debt, amount: 400_000), calendar: calendar)
        #expect(undone.remainingAmount == 400_000)
        #expect(undone.dueDate == debt.dueDate)
    }

    // MARK: - Due date

    @Test func overdueStartsTheDayAfter() {
        let debt = make(due: date(2026, 12, 24, hour: 12))
        #expect(!debt.isOverdue(at: date(2026, 12, 24, hour: 23), calendar: calendar))
        #expect(debt.isOverdue(at: date(2026, 12, 25, hour: 0), calendar: calendar))
        #expect(!make(remaining: 0, due: debt.dueDate).isOverdue(at: date(2027, 1, 1, hour: 0), calendar: calendar))
    }

    @Test func daysUntilDueCountCalendarDays() {
        let debt = make(due: date(2026, 12, 25, hour: 12))
        #expect(debt.daysUntilDue(from: date(2026, 12, 24, hour: 23), calendar: calendar) == 1)
        #expect(debt.daysUntilDue(from: date(2026, 12, 25, hour: 23), calendar: calendar) == 0)
        #expect(debt.daysUntilDue(from: date(2026, 12, 27, hour: 1), calendar: calendar) == -2)
    }

    @Test func twoMonthsLateIsStillOverdueAfterOnePayment() throws {
        let paid = try make(due: date(2026, 10, 5, hour: 12)).paying(400_000, calendar: calendar)
        #expect(paid.dueDate == date(2026, 11, 5, hour: 12))
        #expect(paid.isOverdue(at: date(2026, 12, 24, hour: 9), calendar: calendar))
    }

    @Test func dueDayStaysTheSameAcrossIndonesianTimeZones() throws {
        var bali = calendar
        bali.timeZone = try #require(TimeZone(identifier: "Asia/Makassar"))
        let picked = try #require(bali.date(from: DateComponents(year: 2027, month: 1, day: 5)))
        let due = DebtRules.dueDate(on: picked, calendar: bali)
        #expect(calendar.component(.day, from: due) == 5)
    }
}

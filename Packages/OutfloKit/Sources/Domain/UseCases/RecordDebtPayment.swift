//
//  RecordDebtPayment.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Records a payment on a debt, and keeps it in the history of a monthly one. It creates no transaction, so balances and Summary stay the same.
public struct RecordDebtPayment: Sendable {
    private let debts: any DebtRepository
    private let calendar: Calendar
    private let now: @Sendable () -> Date

    /// Creates the use case.
    /// - Parameter calendar: decides the next due date and which day a payment was made on.
    public init(debts: any DebtRepository, calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.debts = debts
        self.calendar = calendar
        self.now = now
    }

    /// Takes `amount` off the debt `id` and moves a monthly debt to its next due date.
    /// - Parameter paidAt: any moment on the day it was paid; nil means now.
    /// - Throws: `DomainError.notFound`; `.invalidAmount` unless `amount` is above 0 and at most what is left;
    ///   `.invalidDate` when `paidAt` is after today.
    @discardableResult
    public func callAsFunction(id: UUID, amount: Decimal, paidAt: Date? = nil) async throws -> Debt {
        guard let debt = try await debts.debt(id: id) else {
            throw DomainError.notFound
        }
        let paid = try debt.paying(amount, calendar: calendar)
        let recordedAt = now()
        let paidAt = paidAt ?? recordedAt
        guard CalendarDay.days(from: recordedAt, to: paidAt, calendar: calendar) <= 0 else {
            throw DomainError.invalidDate
        }
        guard debt.repeatsMonthly else {
            try await debts.save(paid)
            return paid
        }
        let payment = DebtPayment(
            debtID: debt.id,
            amount: amount,
            paidAt: CalendarDay.noon(on: paidAt, calendar: calendar),
            dueDate: debt.dueDate,
            nextDueDate: paid.dueDate,
            recordedAt: recordedAt
        )
        try await debts.save(paid, adding: payment)
        return paid
    }
}

//
//  AddDebt.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Adds a debt.
public struct AddDebt: Sendable {
    private let debts: any DebtRepository
    private let calendar: Calendar
    private let now: @Sendable () -> Date

    /// Creates the use case.
    /// - Parameter calendar: decides which day the due date is on.
    public init(debts: any DebtRepository, calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.debts = debts
        self.calendar = calendar
        self.now = now
    }

    /// Stores a new debt; a due date in the past is fine and makes it overdue.
    /// - Throws: `DomainError.missingName` for a blank name; `.invalidAmount` unless the remainder and any installment are above 0.
    @discardableResult
    public func callAsFunction(_ draft: DebtDraft) async throws -> Debt {
        let draft = try draft.validated(allowsZeroRemaining: false)
        let debt = Debt(
            name: draft.name,
            remainingAmount: draft.remainingAmount,
            dueDate: DebtRules.dueDate(on: draft.dueDate, calendar: calendar),
            dueDay: calendar.component(.day, from: draft.dueDate),
            repeatsMonthly: draft.repeatsMonthly,
            monthlyInstallment: draft.monthlyInstallment,
            createdAt: now()
        )
        try await debts.save(debt)
        return debt
    }
}

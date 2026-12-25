//
//  UpdateDebt.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Changes a debt; a remainder of 0 marks it paid off, and a later one above 0 makes it active again.
public struct UpdateDebt: Sendable {
    private let debts: any DebtRepository
    private let calendar: Calendar

    /// Creates the use case.
    /// - Parameter calendar: decides which day the due date is on.
    public init(debts: any DebtRepository, calendar: Calendar) {
        self.debts = debts
        self.calendar = calendar
    }

    /// Stores `draft` on the debt `id`. The chosen day of the month changes only when the due day does.
    /// - Throws: `DomainError.notFound`; `.missingName` for a blank name;
    ///   `.invalidAmount` for a negative remainder or an installment not above 0.
    @discardableResult
    public func callAsFunction(id: UUID, draft: DebtDraft) async throws -> Debt {
        let draft = try draft.validated(allowsZeroRemaining: true)
        guard var debt = try await debts.debt(id: id) else {
            throw DomainError.notFound
        }
        debt.name = draft.name
        debt.remainingAmount = draft.remainingAmount
        debt.repeatsMonthly = draft.repeatsMonthly
        debt.monthlyInstallment = draft.monthlyInstallment
        if !calendar.isDate(draft.dueDate, inSameDayAs: debt.dueDate) {
            debt.dueDate = DebtRules.dueDate(on: draft.dueDate, calendar: calendar)
            debt.dueDay = calendar.component(.day, from: draft.dueDate)
        }
        try await debts.save(debt)
        return debt
    }
}

//
//  DebtDraft.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// What the owner fills in for a debt, before it is checked.
public struct DebtDraft: Equatable, Sendable {
    public let name: String
    public let remainingAmount: Decimal
    /// Any moment on the due day.
    public let dueDate: Date
    public let repeatsMonthly: Bool
    /// Ignored for a one-time debt.
    public let monthlyInstallment: Decimal?

    /// Creates a draft.
    public init(name: String, remainingAmount: Decimal, dueDate: Date, repeatsMonthly: Bool, monthlyInstallment: Decimal?) {
        self.name = name
        self.remainingAmount = remainingAmount
        self.dueDate = dueDate
        self.repeatsMonthly = repeatsMonthly
        self.monthlyInstallment = monthlyInstallment
    }
}

extension DebtDraft {
    /// Returns the draft with a trimmed name and, for a one-time debt, without an installment.
    /// - Parameter allowsZeroRemaining: true when editing, where 0 means paid off.
    /// - Throws: `DomainError.missingName` for a blank name; `.invalidAmount` for a remainder or installment out of range.
    func validated(allowsZeroRemaining: Bool) throws -> DebtDraft {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw DomainError.missingName
        }
        guard remainingAmount > 0 || (allowsZeroRemaining && remainingAmount == 0) else {
            throw DomainError.invalidAmount
        }
        let installment = repeatsMonthly ? monthlyInstallment : nil
        if let installment, installment <= 0 {
            throw DomainError.invalidAmount
        }
        return DebtDraft(
            name: trimmedName,
            remainingAmount: remainingAmount,
            dueDate: dueDate,
            repeatsMonthly: repeatsMonthly,
            monthlyInstallment: installment
        )
    }
}

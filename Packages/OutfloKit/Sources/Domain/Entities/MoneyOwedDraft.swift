//
//  MoneyOwedDraft.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// What the owner fills in for money owed to them, before it is checked.
public struct MoneyOwedDraft: Equatable, Sendable {
    public let name: String
    public let remainingAmount: Decimal
    /// Any moment on the return day; nil for none.
    public let dueDate: Date?

    /// Creates a draft.
    public init(name: String, remainingAmount: Decimal, dueDate: Date?) {
        self.name = name
        self.remainingAmount = remainingAmount
        self.dueDate = dueDate
    }
}

extension MoneyOwedDraft {
    /// Returns the draft with a trimmed name.
    /// - Parameter allowsZeroRemaining: true when editing, where 0 means everything is back.
    /// - Throws: `DomainError.missingName` for a blank name; `.invalidAmount` for a remainder out of range.
    func validated(allowsZeroRemaining: Bool) throws -> MoneyOwedDraft {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw DomainError.missingName
        }
        guard remainingAmount > 0 || (allowsZeroRemaining && remainingAmount == 0) else {
            throw DomainError.invalidAmount
        }
        return MoneyOwedDraft(name: trimmedName, remainingAmount: remainingAmount, dueDate: dueDate)
    }
}

//
//  AddMoneyOwed.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Adds money someone owes the owner.
public struct AddMoneyOwed: Sendable {
    private let moneyOwed: any MoneyOwedRepository
    private let calendar: Calendar
    private let now: @Sendable () -> Date

    /// Creates the use case.
    /// - Parameter calendar: decides which day the return date is on.
    public init(moneyOwed: any MoneyOwedRepository, calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.moneyOwed = moneyOwed
        self.calendar = calendar
        self.now = now
    }

    /// Stores a new item; a return date in the past is fine and makes it overdue.
    /// - Throws: `DomainError.missingName` for a blank name; `.invalidAmount` unless the amount is above 0.
    @discardableResult
    public func callAsFunction(_ draft: MoneyOwedDraft) async throws -> MoneyOwed {
        let draft = try draft.validated(allowsZeroRemaining: false)
        let added = MoneyOwed(
            name: draft.name,
            remainingAmount: draft.remainingAmount,
            dueDate: draft.dueDate.map { CalendarDay.noon(on: $0, calendar: calendar) },
            createdAt: now()
        )
        try await moneyOwed.save(added)
        return added
    }
}

//
//  UpdateMoneyOwed.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Changes money owed to the owner; a remainder of 0 settles it, and a later one above 0 makes it active again.
public struct UpdateMoneyOwed: Sendable {
    private let moneyOwed: any MoneyOwedRepository
    private let calendar: Calendar

    /// Creates the use case.
    /// - Parameter calendar: decides which day the return date is on.
    public init(moneyOwed: any MoneyOwedRepository, calendar: Calendar) {
        self.moneyOwed = moneyOwed
        self.calendar = calendar
    }

    /// Stores `draft` on the item `id`; a draft without a date removes the date.
    /// - Throws: `DomainError.notFound`; `.missingName` for a blank name; `.invalidAmount` for a negative remainder.
    @discardableResult
    public func callAsFunction(id: UUID, draft: MoneyOwedDraft) async throws -> MoneyOwed {
        let draft = try draft.validated(allowsZeroRemaining: true)
        guard var updated = try await moneyOwed.moneyOwed(id: id) else {
            throw DomainError.notFound
        }
        updated.name = draft.name
        updated.remainingAmount = draft.remainingAmount
        updated.dueDate = draft.dueDate.map { CalendarDay.noon(on: $0, calendar: calendar) }
        try await moneyOwed.save(updated)
        return updated
    }
}

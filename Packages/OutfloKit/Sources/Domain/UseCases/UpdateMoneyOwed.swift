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
    private let transactions: any TransactionRepository
    private let calendar: Calendar

    /// Creates the use case.
    /// - Parameter calendar: decides which day the return date is on.
    public init(moneyOwed: any MoneyOwedRepository, transactions: any TransactionRepository, calendar: Calendar) {
        self.moneyOwed = moneyOwed
        self.transactions = transactions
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
        let net = MoneyOwedLedger.net(for: id, in: try await transactions.all(), countedOnly: true)
        updated.name = draft.name
        // The draft says what is owed now; the store keeps it without the linked transfers.
        updated.remainingAmount = draft.remainingAmount - net
        updated.dueDate = draft.dueDate.map { CalendarDay.noon(on: $0, calendar: calendar) }
        try await moneyOwed.save(updated)
        return updated.adding(net)
    }
}

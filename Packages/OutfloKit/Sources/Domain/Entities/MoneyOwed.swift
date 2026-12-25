//
//  MoneyOwed.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Money someone still has to pay back to the owner. No wallet, transaction or summary reads it.
public struct MoneyOwed: Equatable, Identifiable, Sendable {
    public let id: UUID
    /// Who owes it, or what it is for; two items may share a name.
    public var name: String
    /// What is still owed, in rupiah; 0 means everything is back.
    public var remainingAmount: Decimal
    /// 12:00 on the day it should be back; nil when no day was agreed.
    public var dueDate: Date?
    public let createdAt: Date

    /// Creates an item.
    public init(id: UUID = UUID(), name: String, remainingAmount: Decimal, dueDate: Date? = nil, createdAt: Date) {
        self.id = id
        self.name = name
        self.remainingAmount = remainingAmount
        self.dueDate = dueDate
        self.createdAt = createdAt
    }
}

// MARK: - Rules

public extension MoneyOwed {
    /// True when nothing is owed anymore.
    var isSettled: Bool {
        remainingAmount <= 0
    }

    /// True from the day after the return date until everything is back; never without a date.
    func isOverdue(at now: Date, calendar: Calendar) -> Bool {
        guard let dueDate, !isSettled else {
            return false
        }
        return CalendarDay.days(from: now, to: dueDate, calendar: calendar) < 0
    }

    /// Returns the item after `amount` came back; the date stays the same.
    /// - Throws: `DomainError.invalidAmount` unless `amount` is above 0 and at most what is still owed.
    func receiving(_ amount: Decimal) throws -> MoneyOwed {
        guard amount > 0, amount <= remainingAmount else {
            throw DomainError.invalidAmount
        }
        var received = self
        received.remainingAmount -= amount
        return received
    }
}

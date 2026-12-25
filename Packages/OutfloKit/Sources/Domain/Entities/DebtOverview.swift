//
//  DebtOverview.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Every debt, ready to list.
public struct DebtOverview: Equatable, Sendable {
    /// Debts with something left to pay, the earliest due date first.
    public let active: [Debt]
    /// Paid-off debts, the latest due date first.
    public let paidOff: [Debt]
    /// What is left to pay on every active debt.
    public let total: Decimal

    /// No debts at all.
    public static let empty = DebtOverview(active: [], paidOff: [], total: 0)

    /// Creates an overview.
    public init(active: [Debt], paidOff: [Debt], total: Decimal) {
        self.active = active
        self.paidOff = paidOff
        self.total = total
    }

    /// True when there are neither active nor paid-off debts.
    public var isEmpty: Bool {
        active.isEmpty && paidOff.isEmpty
    }
}

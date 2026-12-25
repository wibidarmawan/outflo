//
//  DebtPayment.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// One recorded payment on a monthly debt. It is no transaction, so balances and Summary never read it.
public struct DebtPayment: Equatable, Identifiable, Sendable {
    public let id: UUID
    public let debtID: UUID
    /// What was paid, in rupiah.
    public let amount: Decimal
    /// 12:00 on the day it was paid.
    public let paidAt: Date
    /// The due date it covered.
    public let dueDate: Date
    /// The due date it left the debt with; the same as `dueDate` when it paid everything.
    public let nextDueDate: Date
    /// When the owner recorded it; decides which payment is the last.
    public let recordedAt: Date

    /// Creates a payment.
    public init(
        id: UUID = UUID(),
        debtID: UUID,
        amount: Decimal,
        paidAt: Date,
        dueDate: Date,
        nextDueDate: Date,
        recordedAt: Date
    ) {
        self.id = id
        self.debtID = debtID
        self.amount = amount
        self.paidAt = paidAt
        self.dueDate = dueDate
        self.nextDueDate = nextDueDate
        self.recordedAt = recordedAt
    }
}

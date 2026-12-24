//
//  RecordDebtPayment.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Records a payment on a debt. It creates no transaction, so balances and Summary stay the same.
public struct RecordDebtPayment: Sendable {
    private let debts: any DebtRepository
    private let calendar: Calendar

    /// Creates the use case.
    /// - Parameter calendar: decides the next due date.
    public init(debts: any DebtRepository, calendar: Calendar) {
        self.debts = debts
        self.calendar = calendar
    }

    /// Takes `amount` off the debt `id` and moves a monthly debt to its next due date.
    /// - Throws: `DomainError.notFound`; `.invalidAmount` unless `amount` is above 0 and at most what is left.
    @discardableResult
    public func callAsFunction(id: UUID, amount: Decimal) async throws -> Debt {
        guard let debt = try await debts.debt(id: id) else {
            throw DomainError.notFound
        }
        let paid = try debt.paying(amount, calendar: calendar)
        try await debts.save(paid)
        return paid
    }
}

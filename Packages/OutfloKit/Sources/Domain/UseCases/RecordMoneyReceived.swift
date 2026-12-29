//
//  RecordMoneyReceived.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Records that someone paid money back in cash. It creates no transaction, so balances and Summary stay the same.
public struct RecordMoneyReceived: Sendable {
    private let moneyOwed: any MoneyOwedRepository
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(moneyOwed: any MoneyOwedRepository, transactions: any TransactionRepository) {
        self.moneyOwed = moneyOwed
        self.transactions = transactions
    }

    /// Takes `amount` off the item `id`; its date stays the same.
    /// - Throws: `DomainError.notFound`; `.invalidAmount` unless `amount` is above 0 and at most what is still owed.
    @discardableResult
    public func callAsFunction(id: UUID, amount: Decimal) async throws -> MoneyOwed {
        guard let stored = try await moneyOwed.moneyOwed(id: id) else {
            throw DomainError.notFound
        }
        let net = MoneyOwedLedger.net(for: id, in: try await transactions.all(), countedOnly: true)
        let received = try stored.adding(net).receiving(amount)
        try await moneyOwed.save(received.adding(-net))
        return received
    }
}

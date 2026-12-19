//
//  UpdateTransaction.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Saves an edited transaction without changing its review status.
public struct UpdateTransaction: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Saves `transaction`, keeping the stored status.
    /// - Throws: `DomainError.invalidAmount` when the amount is zero or negative, `.notFound` when it is not stored.
    public func callAsFunction(_ transaction: Transaction) async throws {
        if let amount = transaction.amount, amount <= 0 {
            throw DomainError.invalidAmount
        }
        guard let stored = try await transactions.transaction(id: transaction.id) else {
            throw DomainError.notFound
        }
        var updated = transaction
        updated.status = stored.status
        try await transactions.save(updated)
    }
}

//
//  DeleteTransaction.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Deletes a transaction.
public struct DeleteTransaction: Sendable {
    private let transactions: any TransactionRepository

    private let moneyOwed: any MoneyOwedRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository, moneyOwed: any MoneyOwedRepository) {
        self.transactions = transactions
        self.moneyOwed = moneyOwed
    }

    /// Deletes the transaction with `id`.
    /// - Throws: `DomainError.moneyOwedBelowZero` when it is a loan that was repaid.
    public func callAsFunction(id: UUID) async throws {
        if let stored = try await transactions.transaction(id: id) {
            try await moneyOwed.validateRemaining(replacing: stored, with: nil, in: transactions)
        }
        try await transactions.delete(id: id)
    }
}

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

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Deletes the transaction with `id`.
    public func callAsFunction(id: UUID) async throws {
        try await transactions.delete(id: id)
    }
}

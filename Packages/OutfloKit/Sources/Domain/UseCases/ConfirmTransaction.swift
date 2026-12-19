//
//  ConfirmTransaction.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Confirms one pending transaction.
public struct ConfirmTransaction: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Marks the transaction confirmed.
    /// - Throws: `DomainError.notFound`, or `.missingAmount` when it has no amount yet.
    public func callAsFunction(id: UUID) async throws {
        guard var transaction = try await transactions.transaction(id: id) else {
            throw DomainError.notFound
        }
        guard transaction.canBeConfirmed else {
            throw DomainError.missingAmount
        }
        transaction.status = .confirmed
        try await transactions.save(transaction)
    }
}

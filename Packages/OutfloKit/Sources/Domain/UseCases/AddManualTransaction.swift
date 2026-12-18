//
//  AddManualTransaction.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Adds a transaction the owner typed in; it is confirmed at once.
public struct AddManualTransaction: Sendable {
    private let transactions: any TransactionRepository
    private let now: @Sendable () -> Date

    /// Creates the use case.
    public init(transactions: any TransactionRepository, now: @escaping @Sendable () -> Date) {
        self.transactions = transactions
        self.now = now
    }

    /// Stores a confirmed manual transaction.
    /// - Throws: `DomainError.invalidAmount` when `amount` is zero or negative.
    public func callAsFunction(amount: Decimal, categoryID: UUID, place: String?, date: Date) async throws -> Transaction {
        guard amount > 0 else {
            throw DomainError.invalidAmount
        }
        let transaction = Transaction(
            amount: amount,
            date: date,
            categoryID: categoryID,
            place: place,
            status: .confirmed,
            source: .manual,
            parseResult: .ok,
            createdAt: now()
        )
        try await transactions.save(transaction)
        return transaction
    }
}

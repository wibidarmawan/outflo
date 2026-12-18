//
//  ConfirmAllPendingTransactions.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Confirms every pending transaction that was recognized (spec 7.6 "Confirm all").
public struct ConfirmAllPendingTransactions: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Confirms pending, recognized transactions with an amount.
    /// - Returns: how many were confirmed.
    public func callAsFunction() async throws -> Int {
        let confirmable = try await transactions.all().filter(Self.isConfirmable)
        for var transaction in confirmable {
            transaction.status = .confirmed
            try await transactions.save(transaction)
        }
        return confirmable.count
    }

    private static func isConfirmable(_ transaction: Transaction) -> Bool {
        transaction.status == .pending && transaction.parseResult == .ok && transaction.amount != nil
    }
}

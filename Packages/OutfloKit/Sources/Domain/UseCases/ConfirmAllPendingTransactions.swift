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
        let confirmed = try await transactions.all()
            .filter(\.canBeConfirmedInBulk)
            .map { transaction in
                var updated = transaction
                updated.status = .confirmed
                return updated
            }
        guard !confirmed.isEmpty else {
            return 0
        }
        // One write, so the screens reload once instead of once per row.
        try await transactions.saveAll(confirmed)
        return confirmed.count
    }
}

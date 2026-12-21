//
//  GetPendingCount.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Counts transactions waiting for review (the badge number).
public struct GetPendingCount: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Returns the number of pending transactions, leaving out possible promos.
    public func callAsFunction() async throws -> Int {
        try await transactions.all().count { $0.status == .pending && !$0.possiblePromo }
    }
}

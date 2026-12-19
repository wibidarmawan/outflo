//
//  CountCategoryTransactions.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Counts a category's transactions, for the delete confirmation.
public struct CountCategoryTransactions: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Returns how many transactions use `categoryID`.
    public func callAsFunction(categoryID: UUID) async throws -> Int {
        try await transactions.all().count { $0.categoryID == categoryID }
    }
}

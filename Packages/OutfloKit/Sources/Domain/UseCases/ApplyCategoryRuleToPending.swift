//
//  ApplyCategoryRuleToPending.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Applies a learned rule to matching pending transactions without touching confirmed rows (spec 6.3).
public struct ApplyCategoryRuleToPending: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Updates matching pending rows in one `saveAll`, clearing `categoryGuessed`, and returns how many moved.
    @discardableResult
    public func callAsFunction(_ suggestion: CategoryRuleSuggestion) async throws -> Int {
        let updated = try await transactions.all()
            .filter { suggestion.matchesPending($0) }
            .map { transaction in
                var copy = transaction
                copy.categoryID = suggestion.categoryID
                copy.categoryGuessed = false
                return copy
            }
        guard !updated.isEmpty else { return 0 }
        try await transactions.saveAll(updated)
        return updated.count
    }
}

//
//  CountRuleMatches.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Counts other pending transactions that would move when applying a learned rule (spec 6.3).
public struct CountRuleMatches: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Returns the number of pending rows matching `suggestion` whose category differs or is still guessed.
    public func callAsFunction(_ suggestion: CategoryRuleSuggestion) async throws -> Int {
        try await transactions.all().count { suggestion.matchesPending($0) }
    }
}

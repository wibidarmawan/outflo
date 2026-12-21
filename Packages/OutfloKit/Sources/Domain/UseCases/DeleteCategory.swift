//
//  DeleteCategory.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Deletes an owner or removable preset category; its transactions become uncategorized and its rules are removed.
public struct DeleteCategory: Sendable {
    private let categories: any CategoryRepository
    private let transactions: any TransactionRepository
    private let rules: any CategoryRuleRepository

    /// Creates the use case.
    public init(
        categories: any CategoryRepository,
        transactions: any TransactionRepository,
        rules: any CategoryRuleRepository
    ) {
        self.categories = categories
        self.transactions = transactions
        self.rules = rules
    }

    /// Uncategorizes the category's transactions, deletes rules pointing at it, then deletes it.
    /// - Throws: `DomainError.notFound`, `.cannotDeleteBCACategory`, or `.cannotDeleteOtherCategory`.
    public func callAsFunction(id: UUID) async throws {
        guard let category = try await categories.all().first(where: { $0.id == id }) else {
            throw DomainError.notFound
        }
        if category.origin == .bca {
            throw DomainError.cannotDeleteBCACategory
        }
        if category.isOther {
            throw DomainError.cannotDeleteOtherCategory
        }
        // Uncategorize first: a failure halfway leaves the category, never transactions pointing at nothing.
        try await transactions.uncategorize(categoryID: id)
        try await rules.deleteAll(categoryID: id)
        try await categories.delete(id: id)
    }
}

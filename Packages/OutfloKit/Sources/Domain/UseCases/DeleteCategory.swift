//
//  DeleteCategory.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Deletes a category the owner created; its transactions become uncategorized.
public struct DeleteCategory: Sendable {
    private let categories: any CategoryRepository
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(categories: any CategoryRepository, transactions: any TransactionRepository) {
        self.categories = categories
        self.transactions = transactions
    }

    /// Uncategorizes the category's transactions, then deletes it.
    /// - Throws: `DomainError.notFound`, or `.cannotDeleteBCACategory` for a myBCA category.
    public func callAsFunction(id: UUID) async throws {
        guard let category = try await categories.all().first(where: { $0.id == id }) else {
            throw DomainError.notFound
        }
        guard category.origin == .user else {
            throw DomainError.cannotDeleteBCACategory
        }
        // Uncategorize first: a failure halfway leaves the category, never transactions pointing at nothing.
        try await transactions.uncategorize(categoryID: id)
        try await categories.delete(id: id)
    }
}

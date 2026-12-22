//
//  MergeReceipt.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Adds a scanned receipt's details to the notification that recorded the same payment, and confirms it.
public struct MergeReceipt: Sendable {
    private let transactions: any TransactionRepository
    private let categories: any CategoryRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository, categories: any CategoryRepository) {
        self.transactions = transactions
        self.categories = categories
    }

    /// Merges into `match` without adding a row. Its amount, date, label and original text stay.
    /// - Parameters:
    ///   - match: The notification as it was when the owner was asked.
    ///   - store: The store name, added to the note.
    ///   - note: The form's note, added after the store.
    ///   - categoryID: Replaces the stored category when given.
    ///   - walletID: Used only when the notification has no wallet.
    /// - Throws: `DomainError.notFound` when `match` was edited or deleted, or the category isn't stored;
    ///   `.categoryKindMismatch` when the category isn't for expenses.
    public func callAsFunction(
        into match: Transaction,
        store: String?,
        note: String?,
        categoryID: UUID?,
        walletID: UUID?
    ) async throws -> Transaction {
        guard try await transactions.transaction(id: match.id) == match else {
            throw DomainError.notFound
        }
        var merged = match
        if let categoryID {
            try await validateExpenseCategory(id: categoryID)
            merged.categoryID = categoryID
            merged.categoryGuessed = false
        }
        merged.note = ReceiptNote.combined(existing: match.note, store: store, note: note)
        merged.walletID = match.walletID ?? walletID
        merged.status = .confirmed
        try await transactions.save(merged)
        return merged
    }

    private func validateExpenseCategory(id: UUID) async throws {
        guard let category = try await categories.all().first(where: { $0.id == id }) else {
            throw DomainError.notFound
        }
        guard category.kind == .expense else {
            throw DomainError.categoryKindMismatch
        }
    }
}

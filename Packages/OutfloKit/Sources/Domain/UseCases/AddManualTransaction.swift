//
//  AddManualTransaction.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Adds an expense or income the owner typed in or scanned; it is confirmed at once.
public struct AddManualTransaction: Sendable {
    private let transactions: any TransactionRepository
    private let categories: any CategoryRepository
    private let now: @Sendable () -> Date

    /// Creates the use case.
    public init(transactions: any TransactionRepository, categories: any CategoryRepository, now: @escaping @Sendable () -> Date) {
        self.transactions = transactions
        self.categories = categories
        self.now = now
    }

    /// Stores a confirmed expense or income.
    /// - Parameters:
    ///   - label: The store name from a scanned receipt, used to remember its category.
    ///   - source: Where the details came from.
    /// - Throws: `DomainError.invalidAmount` when `amount` is zero or negative, `.notFound` for an unknown category,
    ///   `.categoryKindMismatch` when the category is of the other kind.
    public func callAsFunction(
        kind: CategoryKind,
        amount: Decimal,
        categoryID: UUID,
        walletID: UUID?,
        note: String?,
        date: Date,
        label: String? = nil,
        source: TransactionSource = .manual
    ) async throws -> Transaction {
        guard amount > 0 else {
            throw DomainError.invalidAmount
        }
        guard let category = try await categories.all().first(where: { $0.id == categoryID }) else {
            throw DomainError.notFound
        }
        guard category.kind == kind else {
            throw DomainError.categoryKindMismatch
        }
        let transaction = Transaction(
            amount: amount,
            date: date,
            categoryID: categoryID,
            note: note,
            status: .confirmed,
            source: source,
            parseResult: .ok,
            createdAt: now(),
            kind: Self.transactionKind(for: kind),
            walletID: walletID,
            label: label
        )
        try await transactions.save(transaction)
        return transaction
    }

    private static func transactionKind(for kind: CategoryKind) -> TransactionKind {
        switch kind {
        case .expense: .expense
        case .income: .income
        }
    }
}

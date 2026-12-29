//
//  UpdateTransaction.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Saves an edited transaction without changing its review status.
public struct UpdateTransaction: Sendable {
    private let transactions: any TransactionRepository
    private let categories: any CategoryRepository
    private let moneyOwed: any MoneyOwedRepository

    /// Creates the use case.
    public init(
        transactions: any TransactionRepository,
        categories: any CategoryRepository,
        moneyOwed: any MoneyOwedRepository
    ) {
        self.transactions = transactions
        self.categories = categories
        self.moneyOwed = moneyOwed
    }

    /// Saves `transaction`, keeping the stored status and a notification merged since it was opened.
    /// - Throws: `DomainError.invalidAmount` when the amount is zero, or negative outside an adjustment, `.notFound` when it is not stored,
    ///   `.cannotChangeAdjustment`, `.missingWallet`, `.sameWallet` or `.categoryKindMismatch` when its kind's rules are broken,
    ///   `.moneyOwedBelowZero` when it takes back a loan that was repaid.
    public func callAsFunction(_ transaction: Transaction) async throws {
        guard let stored = try await transactions.transaction(id: transaction.id) else {
            throw DomainError.notFound
        }
        try validateKindChange(from: stored.kind, to: transaction.kind)
        if let amount = transaction.amount, !Self.isValid(amount, for: transaction.kind) {
            throw DomainError.invalidAmount
        }
        var updated = transaction.keepingMerge(from: stored)
        try await validateKindRules(of: updated)
        updated.status = stored.status
        try await moneyOwed.validateRemaining(replacing: stored, with: updated, in: transactions)
        try await transactions.save(updated)
    }

    // MARK: - Validation

    /// Adjustments carry a signed amount; every other kind a positive one.
    private static func isValid(_ amount: Decimal, for kind: TransactionKind?) -> Bool {
        kind == .adjustment ? amount != 0 : amount > 0
    }

    private func validateKindChange(from storedKind: TransactionKind?, to newKind: TransactionKind?) throws {
        guard storedKind != newKind else {
            return
        }
        if storedKind == .adjustment || newKind == .adjustment {
            throw DomainError.cannotChangeAdjustment
        }
    }

    private func validateKindRules(of transaction: Transaction) async throws {
        switch transaction.kind {
        case .transfer:
            try validateTransfer(transaction)
        case .expense, .income:
            try await validateCategory(of: transaction)
        case .adjustment, nil:
            return
        }
    }

    private func validateTransfer(_ transaction: Transaction) throws {
        guard transaction.moneyOwedID == nil else {
            try validateLinkedTransfer(transaction)
            return
        }
        guard let source = transaction.walletID, let destination = transaction.destinationWalletID else {
            throw DomainError.missingWallet
        }
        guard source != destination else {
            throw DomainError.sameWallet
        }
        guard transaction.categoryID == nil else {
            throw DomainError.categoryKindMismatch
        }
    }

    /// A loan or repayment has a wallet on one side and a person on the other.
    private func validateLinkedTransfer(_ transaction: Transaction) throws {
        guard (transaction.walletID == nil) != (transaction.destinationWalletID == nil) else {
            throw DomainError.missingWallet
        }
        guard transaction.categoryID == nil else {
            throw DomainError.categoryKindMismatch
        }
    }

    private func validateCategory(of transaction: Transaction) async throws {
        guard let categoryID = transaction.categoryID else {
            return
        }
        guard let category = try await categories.all().first(where: { $0.id == categoryID }) else {
            throw DomainError.notFound
        }
        guard category.kind == transaction.kind?.categoryKind else {
            throw DomainError.categoryKindMismatch
        }
    }
}

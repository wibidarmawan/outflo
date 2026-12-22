//
//  AddTransfer.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Adds a transfer the owner typed in or scanned between two of their wallets; it is confirmed at once.
public struct AddTransfer: Sendable {
    private let transactions: any TransactionRepository
    private let wallets: any WalletRepository
    private let now: @Sendable () -> Date

    /// Creates the use case.
    public init(transactions: any TransactionRepository, wallets: any WalletRepository, now: @escaping @Sendable () -> Date) {
        self.transactions = transactions
        self.wallets = wallets
        self.now = now
    }

    /// Stores a confirmed transfer from `fromWalletID` to `toWalletID`.
    /// - Parameter source: Where the details came from.
    /// - Throws: `DomainError.sameWallet`, `.invalidAmount` when `amount` is zero or negative,
    ///   `.notFound` when either wallet is not stored.
    public func callAsFunction(
        fromWalletID: UUID,
        toWalletID: UUID,
        amount: Decimal,
        note: String?,
        date: Date,
        source: TransactionSource = .manual
    ) async throws -> Transaction {
        guard fromWalletID != toWalletID else {
            throw DomainError.sameWallet
        }
        guard amount > 0 else {
            throw DomainError.invalidAmount
        }
        guard try await wallets.wallet(id: fromWalletID) != nil, try await wallets.wallet(id: toWalletID) != nil else {
            throw DomainError.notFound
        }
        let transfer = Transaction(
            amount: amount,
            date: date,
            note: note,
            status: .confirmed,
            source: source,
            parseResult: .ok,
            createdAt: now(),
            kind: .transfer,
            walletID: fromWalletID,
            destinationWalletID: toWalletID
        )
        try await transactions.save(transfer)
        return transfer
    }
}

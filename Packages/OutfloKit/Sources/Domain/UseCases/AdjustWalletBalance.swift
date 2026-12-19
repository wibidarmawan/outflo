//
//  AdjustWalletBalance.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Records the difference between a wallet's computed balance and the balance the owner sees.
public struct AdjustWalletBalance: Sendable {
    private let wallets: any WalletRepository
    private let transactions: any TransactionRepository
    private let now: @Sendable () -> Date

    /// Creates the use case.
    public init(wallets: any WalletRepository, transactions: any TransactionRepository, now: @escaping @Sendable () -> Date) {
        self.wallets = wallets
        self.transactions = transactions
        self.now = now
    }

    /// Stores a confirmed adjustment of `actualBalance` minus the current balance.
    /// - Returns: The adjustment, or nil when the balance already matches and nothing was saved.
    /// - Throws: `DomainError.notFound` when the wallet is not stored.
    public func callAsFunction(walletID: UUID, actualBalance: Decimal) async throws -> Transaction? {
        guard let wallet = try await wallets.wallet(id: walletID) else {
            throw DomainError.notFound
        }
        let difference = actualBalance - wallet.balance(applying: try await transactions.all())
        guard difference != 0 else {
            return nil
        }
        let date = now()
        let adjustment = Transaction(
            amount: difference,
            date: date,
            status: .confirmed,
            source: .manual,
            parseResult: .ok,
            createdAt: date,
            kind: .adjustment,
            walletID: walletID
        )
        try await transactions.save(adjustment)
        return adjustment
    }
}

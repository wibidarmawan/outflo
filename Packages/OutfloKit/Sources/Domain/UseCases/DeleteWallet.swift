//
//  DeleteWallet.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Deletes a wallet no transaction uses.
public struct DeleteWallet: Sendable {
    private let wallets: any WalletRepository
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(wallets: any WalletRepository, transactions: any TransactionRepository) {
        self.wallets = wallets
        self.transactions = transactions
    }

    /// Removes the wallet `id`.
    /// - Throws: `DomainError.walletInUse` when a transaction has it as its wallet or transfer destination.
    public func callAsFunction(id: UUID) async throws {
        let isInUse = try await transactions.all().contains { $0.walletID == id || $0.destinationWalletID == id }
        guard !isInUse else {
            throw DomainError.walletInUse
        }
        try await wallets.delete(id: id)
    }
}

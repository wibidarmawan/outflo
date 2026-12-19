//
//  GetWalletBalances.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Computes every wallet's current balance.
public struct GetWalletBalances: Sendable {
    private let wallets: any WalletRepository
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(wallets: any WalletRepository, transactions: any TransactionRepository) {
        self.wallets = wallets
        self.transactions = transactions
    }

    /// Returns each wallet with its balance, in `GetWallets` order.
    public func callAsFunction() async throws -> [WalletBalance] {
        let orderedWallets = try await GetWallets(wallets: wallets)()
        let allTransactions = try await transactions.all()
        return orderedWallets.map { WalletBalance(wallet: $0, balance: $0.balance(applying: allTransactions)) }
    }
}

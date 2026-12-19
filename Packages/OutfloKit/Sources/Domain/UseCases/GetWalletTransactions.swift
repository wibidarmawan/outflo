//
//  GetWalletTransactions.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Lists every transaction that involves one wallet.
public struct GetWalletTransactions: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Returns the transactions with `walletID` as wallet or transfer destination, newest first,
    /// including those dated before the wallet's balance start.
    public func callAsFunction(walletID: UUID) async throws -> [Transaction] {
        try await transactions.all()
            .filter { $0.walletID == walletID || $0.destinationWalletID == walletID }
            .sorted { $0.date > $1.date }
    }
}

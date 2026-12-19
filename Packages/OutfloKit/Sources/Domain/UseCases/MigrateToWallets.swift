//
//  MigrateToWallets.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Moves the owner's existing notification transactions onto a BCA wallet; safe to run again.
public struct MigrateToWallets: Sendable {
    private let wallets: any WalletRepository
    private let transactions: any TransactionRepository
    private let now: @Sendable () -> Date

    /// Creates the use case.
    public init(wallets: any WalletRepository, transactions: any TransactionRepository, now: @escaping @Sendable () -> Date) {
        self.wallets = wallets
        self.transactions = transactions
        self.now = now
    }

    /// Finds or adds the BCA wallet, then assigns it to every notification transaction without a wallet, in one write.
    /// - Parameter currentBalance: The BCA balance now; used only when the wallet is added.
    /// - Returns: The BCA wallet.
    public func callAsFunction(currentBalance: Decimal) async throws -> Wallet {
        let bcaWallet = try await bcaWallet(addingWithBalance: currentBalance)
        let unassigned = try await transactions.all().filter { $0.source == .notification && $0.walletID == nil }
        guard !unassigned.isEmpty else {
            return bcaWallet
        }
        let assigned = unassigned.map { transaction in
            var updated = transaction
            updated.walletID = bcaWallet.id
            return updated
        }
        try await transactions.saveAll(assigned)
        return bcaWallet
    }

    /// The wallet that owns myBCA, or a new one from the BCA preset with `balance`.
    private func bcaWallet(addingWithBalance balance: Decimal) async throws -> Wallet {
        if let existing = try await wallets.all().first(where: { $0.sourceAppNames.contains(IntakeRules.bcaAppName) }) {
            return existing
        }
        return try await AddWallet(wallets: wallets, now: now)(preset: WalletPresets.bca, name: WalletPresets.bca.name, balance: balance)
    }
}

//
//  RenameWallet.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Renames a wallet.
public struct RenameWallet: Sendable {
    private let wallets: any WalletRepository

    /// Creates the use case.
    public init(wallets: any WalletRepository) {
        self.wallets = wallets
    }

    /// Stores the trimmed `name` on the wallet `id`.
    /// - Throws: `DomainError.notFound`; `.invalidAmount` for a blank name;
    ///   `.duplicateWalletName` when another wallet has the name, ignoring case.
    public func callAsFunction(id: UUID, name: String) async throws {
        guard var wallet = try await wallets.wallet(id: id) else {
            throw DomainError.notFound
        }
        wallet.name = try Wallet.validatedName(name, among: try await wallets.all(), excluding: id)
        try await wallets.save(wallet)
    }
}

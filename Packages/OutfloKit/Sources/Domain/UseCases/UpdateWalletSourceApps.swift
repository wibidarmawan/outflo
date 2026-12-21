//
//  UpdateWalletSourceApps.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Updates the notification source app names linked to a wallet.
public struct UpdateWalletSourceApps: Sendable {
    private let wallets: any WalletRepository

    /// Creates the use case.
    /// - Parameter wallets: The wallet repository.
    public init(wallets: any WalletRepository) {
        self.wallets = wallets
    }

    /// Normalizes `appNames` and stores them on the wallet `walletID`.
    /// - Parameters:
    ///   - walletID: The identifier of the wallet to update.
    ///   - appNames: The raw app names entered by the owner.
    /// - Returns: The updated wallet after saving.
    /// - Throws: `DomainError.notFound` when the wallet does not exist;
    ///   `DomainError.sourceAppInUse` when another wallet already owns one of the app names.
    public func callAsFunction(walletID: UUID, appNames: [String]) async throws -> Wallet {
        let allWallets = try await wallets.all()
        guard var wallet = allWallets.first(where: { $0.id == walletID }) else {
            throw DomainError.notFound
        }

        let cleaned = normalized(appNames)
        let otherWallets = allWallets.filter { $0.id != walletID }
        let hasConflict = cleaned.contains { name in
            otherWallets.contains { $0.ownsSourceApp(named: name) }
        }
        guard !hasConflict else {
            throw DomainError.sourceAppInUse
        }

        wallet.sourceAppNames = cleaned
        try await wallets.save(wallet)
        return wallet
    }

    private func normalized(_ appNames: [String]) -> [String] {
        var cleaned: [String] = []
        for name in appNames {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let alreadyIncluded = cleaned.contains { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
            if !alreadyIncluded {
                cleaned.append(trimmed)
            }
        }
        return cleaned
    }
}

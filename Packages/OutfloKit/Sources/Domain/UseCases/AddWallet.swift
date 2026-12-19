//
//  AddWallet.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Adds a wallet from a preset or with a custom name.
public struct AddWallet: Sendable {
    private let wallets: any WalletRepository
    private let now: @Sendable () -> Date

    /// Creates the use case.
    public init(wallets: any WalletRepository, now: @escaping @Sendable () -> Date) {
        self.wallets = wallets
        self.now = now
    }

    /// Stores a new wallet whose balance starts now.
    /// - Parameters:
    ///   - preset: The preset to copy type, style and apps from; nil for a custom wallet of type `.other`.
    ///   - name: The wallet name; with a preset, a blank name means the preset's name.
    ///   - balance: The current balance, in rupiah.
    /// - Throws: `DomainError.invalidAmount` for a negative balance or a blank custom name;
    ///   `.duplicateWalletName` when the name exists, ignoring case.
    public func callAsFunction(preset: WalletPreset?, name: String, balance: Decimal) async throws -> Wallet {
        guard balance >= 0 else {
            throw DomainError.invalidAmount
        }
        let existing = try await wallets.all()
        let wallet: Wallet
        if let preset {
            wallet = try makeWallet(from: preset, name: name, balance: balance, existing: existing)
        } else {
            wallet = Wallet(
                name: try Wallet.validatedName(name, among: existing),
                type: .other,
                colorKey: WalletPresets.otherStyle.colorKey,
                symbolName: WalletPresets.otherStyle.symbolName,
                openingBalance: balance,
                balanceStartDate: now()
            )
        }
        try await wallets.save(wallet)
        return wallet
    }

    private func makeWallet(from preset: WalletPreset, name: String, balance: Decimal, existing: [Wallet]) throws -> Wallet {
        let isNameBlank = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let ownedAppNames = Set(existing.flatMap(\.sourceAppNames))
        return Wallet(
            name: try Wallet.validatedName(isNameBlank ? preset.name : name, among: existing),
            type: preset.type,
            presetKey: preset.key,
            colorKey: preset.colorKey,
            symbolName: preset.symbolName,
            openingBalance: balance,
            balanceStartDate: now(),
            sourceAppNames: preset.sourceAppNames.filter { !ownedAppNames.contains($0) }
        )
    }
}

//
//  Wallet.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// A place the owner keeps money: a bank account, an e-wallet or cash.
public struct Wallet: Equatable, Identifiable, Sendable {
    public let id: UUID
    /// The unique display name, e.g. "BCA".
    public var name: String
    public let type: WalletType
    /// The key of the preset this wallet was created from; nil for a custom wallet.
    public let presetKey: String?
    public let colorKey: CategoryColorKey
    public let symbolName: String
    /// The balance at `balanceStartDate`, in rupiah.
    public let openingBalance: Decimal
    /// Transactions dated before this do not affect the balance.
    public let balanceStartDate: Date
    /// The notification app names whose transactions belong to this wallet.
    public var sourceAppNames: [String]

    /// Creates a wallet.
    public init(
        id: UUID = UUID(),
        name: String,
        type: WalletType,
        presetKey: String? = nil,
        colorKey: CategoryColorKey,
        symbolName: String,
        openingBalance: Decimal,
        balanceStartDate: Date,
        sourceAppNames: [String] = []
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.presetKey = presetKey
        self.colorKey = colorKey
        self.symbolName = symbolName
        self.openingBalance = openingBalance
        self.balanceStartDate = balanceStartDate
        self.sourceAppNames = sourceAppNames
    }
}

/// The kind of place a wallet is.
public enum WalletType: String, CaseIterable, Sendable {
    case bank, ewallet, cash, other
}

/// A wallet with its current balance.
public struct WalletBalance: Equatable, Sendable {
    public let wallet: Wallet
    public let balance: Decimal

    /// Creates a wallet balance.
    public init(wallet: Wallet, balance: Decimal) {
        self.wallet = wallet
        self.balance = balance
    }
}

// MARK: - Name and balance rules

public extension Wallet {
    /// True when this wallet's name equals `name`, ignoring case.
    func isNamed(_ name: String) -> Bool {
        self.name.caseInsensitiveCompare(name) == .orderedSame
    }

    /// True when any `sourceAppNames` entry equals `name` trimmed of whitespace and newlines, ignoring case.
    /// Blank names never match.
    func ownsSourceApp(named name: String) -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return false }
        return sourceAppNames.contains {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare(trimmedName) == .orderedSame
        }
    }

    /// True when something dated `date` came before the opening balance, which already includes it.
    func isBeforeOpeningBalance(_ date: Date) -> Bool {
        date < balanceStartDate
    }

    /// The opening balance plus the effects of the transactions dated on or after `balanceStartDate`.
    /// - Parameter transactions: Every stored transaction; uncounted and unrelated ones add nothing.
    func balance(applying transactions: [Transaction]) -> Decimal {
        transactions
            .filter { !isBeforeOpeningBalance($0.date) }
            .reduce(openingBalance) { $0 + $1.balanceEffect(on: id) }
    }
}

extension Wallet {
    /// `name` trimmed, after checking it is not empty and no other wallet uses it.
    /// - Parameters:
    ///   - name: The name the owner typed.
    ///   - existing: The stored wallets.
    ///   - excludedID: The wallet being renamed, which may keep its own name.
    /// - Throws: `DomainError.invalidAmount` when the name is blank; `.duplicateWalletName` when it is taken.
    static func validatedName(_ name: String, among existing: [Wallet], excluding excludedID: UUID? = nil) throws -> String {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw DomainError.invalidAmount
        }
        guard !existing.contains(where: { $0.id != excludedID && $0.isNamed(trimmedName) }) else {
            throw DomainError.duplicateWalletName
        }
        return trimmedName
    }
}

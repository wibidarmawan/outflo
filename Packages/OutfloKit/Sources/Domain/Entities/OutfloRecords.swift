//
//  OutfloRecords.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Every record in the store. Lists are sorted by id, so two values with the same records are equal.
public struct OutfloRecords: Equatable, Sendable {
    /// Every transaction.
    public let transactions: [Transaction]
    /// Every category.
    public let categories: [Category]
    /// The learned category rules.
    public let categoryRules: [CategoryRule]
    /// Every wallet.
    public let wallets: [Wallet]
    /// What the owner still has to pay.
    public let debts: [Debt]
    /// The payments recorded on debts.
    public let debtPayments: [DebtPayment]
    /// What others still owe the owner.
    public let moneyOwed: [MoneyOwed]
    /// The owner's things of value.
    public let fixedAssets: [FixedAsset]

    /// Creates the records, sorting each list by id.
    public init(
        transactions: [Transaction] = [],
        categories: [Category] = [],
        categoryRules: [CategoryRule] = [],
        wallets: [Wallet] = [],
        debts: [Debt] = [],
        debtPayments: [DebtPayment] = [],
        moneyOwed: [MoneyOwed] = [],
        fixedAssets: [FixedAsset] = []
    ) {
        self.transactions = Self.sortedByID(transactions)
        self.categories = Self.sortedByID(categories)
        self.categoryRules = Self.sortedByID(categoryRules)
        self.wallets = Self.sortedByID(wallets)
        self.debts = Self.sortedByID(debts)
        self.debtPayments = Self.sortedByID(debtPayments)
        self.moneyOwed = Self.sortedByID(moneyOwed)
        self.fixedAssets = Self.sortedByID(fixedAssets)
    }

    /// True when there is no record of any kind.
    public var isEmpty: Bool {
        transactions.isEmpty && categories.isEmpty && categoryRules.isEmpty && wallets.isEmpty
            && debts.isEmpty && debtPayments.isEmpty && moneyOwed.isEmpty && fixedAssets.isEmpty
    }

    private static func sortedByID<Record: Identifiable>(_ records: [Record]) -> [Record] where Record.ID == UUID {
        records.sorted { $0.id.uuidString < $1.id.uuidString }
    }
}

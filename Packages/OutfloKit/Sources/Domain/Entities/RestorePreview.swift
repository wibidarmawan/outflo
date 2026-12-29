//
//  RestorePreview.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// How many records of each kind the owner is shown before a restore.
public struct BackupCounts: Equatable, Sendable {
    /// Number of transactions.
    public let transactions: Int
    /// Number of categories.
    public let categories: Int
    /// Number of wallets.
    public let wallets: Int
    /// Number of debts.
    public let debts: Int
    /// Number of amounts others owe.
    public let moneyOwed: Int
    /// Number of fixed assets.
    public let fixedAssets: Int

    /// Creates the counts.
    public init(transactions: Int, categories: Int, wallets: Int, debts: Int, moneyOwed: Int, fixedAssets: Int) {
        self.transactions = transactions
        self.categories = categories
        self.wallets = wallets
        self.debts = debts
        self.moneyOwed = moneyOwed
        self.fixedAssets = fixedAssets
    }

    /// Counts `records`.
    init(_ records: OutfloRecords) {
        self.init(
            transactions: records.transactions.count,
            categories: records.categories.count,
            wallets: records.wallets.count,
            debts: records.debts.count,
            moneyOwed: records.moneyOwed.count,
            fixedAssets: records.fixedAssets.count
        )
    }
}

/// What restoring a backup would replace, shown before the owner agrees.
public struct RestorePreview: Equatable, Sendable {
    /// The backup to restore.
    public let backup: Backup
    /// The data on the phone when the preview was made.
    public let current: Backup

    /// Creates a preview.
    public init(backup: Backup, current: Backup) {
        self.backup = backup
        self.current = current
    }

    /// What the backup holds.
    public var backupCounts: BackupCounts {
        BackupCounts(backup.records)
    }

    /// What the phone holds, or nil when it has no records.
    public var currentCounts: BackupCounts? {
        current.records.isEmpty ? nil : BackupCounts(current.records)
    }

    /// How many records on the phone, of the counted kinds, the backup lacks.
    public var missingCount: Int {
        let phone = current.records
        let file = backup.records
        return Self.missing(phone.transactions, from: file.transactions)
            + Self.missing(phone.categories, from: file.categories)
            + Self.missing(phone.wallets, from: file.wallets)
            + Self.missing(phone.debts, from: file.debts)
            + Self.missing(phone.moneyOwed, from: file.moneyOwed)
            + Self.missing(phone.fixedAssets, from: file.fixedAssets)
    }

    private static func missing<Record: Identifiable>(_ records: [Record], from others: [Record]) -> Int {
        Set(records.map(\.id)).subtracting(others.map(\.id)).count
    }
}

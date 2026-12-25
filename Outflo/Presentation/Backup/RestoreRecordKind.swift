//
//  RestoreRecordKind.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// A kind of record the restore summary counts, in the order it shows them.
enum RestoreRecordKind: CaseIterable {
    case transactions, categories, wallets, debts, moneyOwed, fixedAssets

    /// The kind's name.
    var titleKey: LocalizedStringKey {
        switch self {
        case .transactions: "tab.transactions"
        case .categories: "settings.categories"
        case .wallets: "tab.wallets"
        case .debts: "debts.title"
        case .moneyOwed: "owed.title"
        case .fixedAssets: "fixedAssets.title"
        }
    }

    /// How many records of this kind `counts` holds.
    func count(in counts: BackupCounts) -> Int {
        switch self {
        case .transactions: counts.transactions
        case .categories: counts.categories
        case .wallets: counts.wallets
        case .debts: counts.debts
        case .moneyOwed: counts.moneyOwed
        case .fixedAssets: counts.fixedAssets
        }
    }
}

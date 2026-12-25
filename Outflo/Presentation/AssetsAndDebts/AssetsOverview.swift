//
//  AssetsOverview.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain

/// Everything on the Assets & Debts tab, one overview per type.
nonisolated struct AssetsOverview: Equatable {
    var debts: DebtOverview
    var moneyOwed: MoneyOwedOverview
    var fixedAssets: FixedAssetOverview

    /// Nothing of any type.
    static let empty = AssetsOverview(debts: .empty, moneyOwed: .empty, fixedAssets: .empty)

    /// True when no type has any item, settled ones included.
    var isEmpty: Bool {
        debts.isEmpty && moneyOwed.isEmpty && fixedAssets.isEmpty
    }
}

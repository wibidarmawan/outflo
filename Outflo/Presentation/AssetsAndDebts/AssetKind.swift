//
//  AssetKind.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

/// The types on the Assets & Debts tab; the id of each type's "Show All" row, to scroll to it.
nonisolated enum AssetKind: Hashable {
    case debts, moneyOwed, fixedAssets
}

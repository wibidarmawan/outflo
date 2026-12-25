//
//  AssetItem.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// One card of any type, for what the types share: asking before deleting.
enum AssetItem: Identifiable {
    case debt(Debt), moneyOwed(MoneyOwed), fixedAsset(FixedAsset)

    var id: UUID {
        switch self {
        case .debt(let debt): debt.id
        case .moneyOwed(let moneyOwed): moneyOwed.id
        case .fixedAsset(let fixedAsset): fixedAsset.id
        }
    }

    var name: String {
        switch self {
        case .debt(let debt): debt.name
        case .moneyOwed(let moneyOwed): moneyOwed.name
        case .fixedAsset(let fixedAsset): fixedAsset.name
        }
    }

    /// What is lost by deleting it.
    var deletionMessageKey: LocalizedStringKey {
        switch self {
        case .debt: "debt.delete.message"
        case .moneyOwed: "owed.delete.message"
        case .fixedAsset: "fixedAsset.delete.message"
        }
    }
}

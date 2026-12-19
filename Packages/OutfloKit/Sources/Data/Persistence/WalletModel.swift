//
//  WalletModel.swift
//  Data
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import Foundation
import SwiftData

/// SwiftData record of a `Wallet`; enums are stored as raw strings.
@Model
final class WalletModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var type: String
    var presetKey: String?
    var colorKey: String
    var symbolName: String
    var openingBalance: Decimal
    var balanceStartDate: Date
    var sourceAppNames: [String]

    /// Creates a record from a Domain wallet.
    init(_ entity: Wallet) {
        id = entity.id
        name = entity.name
        type = entity.type.rawValue
        presetKey = entity.presetKey
        colorKey = entity.colorKey.rawValue
        symbolName = entity.symbolName
        openingBalance = entity.openingBalance
        balanceStartDate = entity.balanceStartDate
        sourceAppNames = entity.sourceAppNames
    }

    /// Copies `entity` into this record.
    func update(from entity: Wallet) {
        name = entity.name
        type = entity.type.rawValue
        presetKey = entity.presetKey
        colorKey = entity.colorKey.rawValue
        symbolName = entity.symbolName
        openingBalance = entity.openingBalance
        balanceStartDate = entity.balanceStartDate
        sourceAppNames = entity.sourceAppNames
    }

    /// The Domain wallet. An unknown type falls back to other and an unknown color to the first rotation color.
    var entity: Wallet {
        Wallet(
            id: id,
            name: name,
            type: WalletType(rawValue: type) ?? .other,
            presetKey: presetKey,
            colorKey: CategoryColorKey(rawValue: colorKey) ?? CategoryCatalog.rotation[0],
            symbolName: symbolName,
            openingBalance: openingBalance,
            balanceStartDate: balanceStartDate,
            sourceAppNames: sourceAppNames
        )
    }
}

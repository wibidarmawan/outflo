//
//  FixedAssetModel.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import SwiftData

/// SwiftData record of a `FixedAsset`.
@Model
final class FixedAssetModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var value: Decimal
    var valueDate: Date
    var purchasePrice: Decimal?
    var createdAt: Date

    /// Creates a record from a Domain asset.
    init(_ entity: FixedAsset) {
        id = entity.id
        name = entity.name
        value = entity.value
        valueDate = entity.valueDate
        purchasePrice = entity.purchasePrice
        createdAt = entity.createdAt
    }

    /// Copies `entity` into this record.
    func update(from entity: FixedAsset) {
        name = entity.name
        value = entity.value
        valueDate = entity.valueDate
        purchasePrice = entity.purchasePrice
        createdAt = entity.createdAt
    }

    /// The Domain asset.
    var entity: FixedAsset {
        FixedAsset(
            id: id,
            name: name,
            value: value,
            valueDate: valueDate,
            purchasePrice: purchasePrice,
            createdAt: createdAt
        )
    }
}

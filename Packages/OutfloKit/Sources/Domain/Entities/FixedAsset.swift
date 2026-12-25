//
//  FixedAsset.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Something of value the owner has, such as a motorcycle or a house. No wallet, transaction or summary reads it.
public struct FixedAsset: Equatable, Identifiable, Sendable {
    public let id: UUID
    /// What it is; two assets may share a name.
    public var name: String
    /// What it is worth in rupiah, by the owner's own estimate.
    public var value: Decimal
    /// 12:00 on the day `value` was estimated.
    public var valueDate: Date
    /// What it cost, in rupiah; nil when the owner left it out.
    public var purchasePrice: Decimal?
    public let createdAt: Date

    /// Creates an asset.
    public init(
        id: UUID = UUID(),
        name: String,
        value: Decimal,
        valueDate: Date,
        purchasePrice: Decimal? = nil,
        createdAt: Date
    ) {
        self.id = id
        self.name = name
        self.value = value
        self.valueDate = valueDate
        self.purchasePrice = purchasePrice
        self.createdAt = createdAt
    }
}

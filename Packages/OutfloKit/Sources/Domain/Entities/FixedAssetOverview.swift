//
//  FixedAssetOverview.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// All fixed assets, ready to list.
public struct FixedAssetOverview: Equatable, Sendable {
    /// Every asset, the most valuable first.
    public let assets: [FixedAsset]
    /// What all assets are worth together.
    public let total: Decimal

    /// No assets.
    public static let empty = FixedAssetOverview(assets: [], total: 0)

    /// Creates an overview.
    public init(assets: [FixedAsset], total: Decimal) {
        self.assets = assets
        self.total = total
    }

    /// True when there are no assets.
    public var isEmpty: Bool {
        assets.isEmpty
    }
}

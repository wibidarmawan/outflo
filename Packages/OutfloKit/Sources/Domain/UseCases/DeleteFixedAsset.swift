//
//  DeleteFixedAsset.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Deletes a fixed asset.
public struct DeleteFixedAsset: Sendable {
    private let fixedAssets: any FixedAssetRepository

    /// Creates the use case.
    public init(fixedAssets: any FixedAssetRepository) {
        self.fixedAssets = fixedAssets
    }

    /// Removes the asset `id`; does nothing when it is not stored.
    public func callAsFunction(id: UUID) async throws {
        try await fixedAssets.delete(id: id)
    }
}

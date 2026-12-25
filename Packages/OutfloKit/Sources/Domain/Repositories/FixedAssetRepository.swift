//
//  FixedAssetRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Stores the owner's fixed assets.
public protocol FixedAssetRepository: Sendable {
    func all() async throws -> [FixedAsset]
    /// The asset with `id`, or nil when it is not stored.
    func fixedAsset(id: UUID) async throws -> FixedAsset?
    /// Inserts or updates by `id`.
    func save(_ fixedAsset: FixedAsset) async throws
    /// Removes the asset with `id`; does nothing when it is not stored.
    func delete(id: UUID) async throws
}

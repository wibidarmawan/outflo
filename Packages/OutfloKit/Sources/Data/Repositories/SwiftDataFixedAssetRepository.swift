//
//  SwiftDataFixedAssetRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import SwiftData

/// Stores the owner's fixed assets in SwiftData on its own serial model context.
@ModelActor
public actor SwiftDataFixedAssetRepository: FixedAssetRepository {
    public func all() throws -> [FixedAsset] {
        try modelContext.fetch(FetchDescriptor<FixedAssetModel>()).map(\.entity)
    }

    public func fixedAsset(id: UUID) throws -> FixedAsset? {
        try model(id: id)?.entity
    }

    public func save(_ fixedAsset: FixedAsset) throws {
        if let existing = try model(id: fixedAsset.id) {
            existing.update(from: fixedAsset)
        } else {
            modelContext.insert(FixedAssetModel(fixedAsset))
        }
        try modelContext.commit()
    }

    public func delete(id: UUID) throws {
        guard let existing = try model(id: id) else {
            return
        }
        modelContext.delete(existing)
        try modelContext.commit()
    }

    // MARK: - Helpers

    private func model(id: UUID) throws -> FixedAssetModel? {
        var descriptor = FetchDescriptor<FixedAssetModel>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}

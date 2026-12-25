//
//  AddFixedAsset.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Adds a fixed asset.
public struct AddFixedAsset: Sendable {
    private let fixedAssets: any FixedAssetRepository
    private let calendar: Calendar
    private let now: @Sendable () -> Date

    /// Creates the use case.
    /// - Parameter calendar: decides which day the value date is on.
    public init(fixedAssets: any FixedAssetRepository, calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.fixedAssets = fixedAssets
        self.calendar = calendar
        self.now = now
    }

    /// Stores a new asset.
    /// - Throws: `DomainError.missingName` for a blank name; `.invalidAmount` unless the value and a given purchase price
    ///   are above 0; `.invalidDate` for a value date after today.
    @discardableResult
    public func callAsFunction(_ draft: FixedAssetDraft) async throws -> FixedAsset {
        let createdAt = now()
        let draft = try draft.validated(now: createdAt, calendar: calendar)
        let added = FixedAsset(
            name: draft.name,
            value: draft.value,
            valueDate: draft.valueDate,
            purchasePrice: draft.purchasePrice,
            createdAt: createdAt
        )
        try await fixedAssets.save(added)
        return added
    }
}

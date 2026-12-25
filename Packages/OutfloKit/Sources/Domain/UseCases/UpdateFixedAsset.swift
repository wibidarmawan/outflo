//
//  UpdateFixedAsset.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Changes a fixed asset. It stores the draft's value date as it is; the form decides when a new value counts from today.
public struct UpdateFixedAsset: Sendable {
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

    /// Stores `draft` on the asset `id`; a draft without a purchase price removes it.
    /// - Throws: `DomainError.notFound`; `.missingName` for a blank name; `.invalidAmount` unless the value and a given
    ///   purchase price are above 0; `.invalidDate` for a value date after today.
    @discardableResult
    public func callAsFunction(id: UUID, draft: FixedAssetDraft) async throws -> FixedAsset {
        let draft = try draft.validated(now: now(), calendar: calendar)
        guard var updated = try await fixedAssets.fixedAsset(id: id) else {
            throw DomainError.notFound
        }
        updated.name = draft.name
        updated.value = draft.value
        updated.valueDate = draft.valueDate
        updated.purchasePrice = draft.purchasePrice
        try await fixedAssets.save(updated)
        return updated
    }
}

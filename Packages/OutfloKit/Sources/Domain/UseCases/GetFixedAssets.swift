//
//  GetFixedAssets.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Lists all fixed assets, the most valuable first, with their total.
public struct GetFixedAssets: Sendable {
    private let fixedAssets: any FixedAssetRepository

    /// Creates the use case.
    public init(fixedAssets: any FixedAssetRepository) {
        self.fixedAssets = fixedAssets
    }

    /// Returns every asset by value, the largest first, with the total.
    public func callAsFunction() async throws -> FixedAssetOverview {
        let all = try await fixedAssets.all()
        return FixedAssetOverview(assets: all.sorted(by: precedes), total: all.reduce(0) { $0 + $1.value })
    }

    /// Compares values, then names ignoring case, then when they were added, so twins never swap places.
    private func precedes(_ lhs: FixedAsset, _ rhs: FixedAsset) -> Bool {
        guard lhs.value == rhs.value else {
            return lhs.value > rhs.value
        }
        switch lhs.name.caseInsensitiveCompare(rhs.name) {
        case .orderedAscending: return true
        case .orderedDescending: return false
        case .orderedSame: return lhs.createdAt < rhs.createdAt
        }
    }
}

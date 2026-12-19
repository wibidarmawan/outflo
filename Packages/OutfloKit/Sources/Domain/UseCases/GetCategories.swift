//
//  GetCategories.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Lists categories by name.
public struct GetCategories: Sendable {
    private let categories: any CategoryRepository

    /// Creates the use case.
    public init(categories: any CategoryRepository) {
        self.categories = categories
    }

    /// Returns all categories, name ascending.
    public func callAsFunction() async throws -> [Category] {
        try await categories.all()
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

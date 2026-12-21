//
//  GetCategoryRules.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Lists learned category rules sorted by label.
public struct GetCategoryRules: Sendable {
    private let rules: any CategoryRuleRepository

    /// Creates the use case.
    public init(rules: any CategoryRuleRepository) {
        self.rules = rules
    }

    /// Returns all stored category rules sorted by label.
    public func callAsFunction() async throws -> [CategoryRule] {
        try await rules.all().sorted {
            $0.label.localizedStandardCompare($1.label) == .orderedAscending
        }
    }
}

//
//  DeleteCategoryRule.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Deletes a learned category rule.
public struct DeleteCategoryRule: Sendable {
    private let rules: any CategoryRuleRepository

    /// Creates the use case.
    public init(rules: any CategoryRuleRepository) {
        self.rules = rules
    }

    /// Deletes the rule with `id`.
    public func callAsFunction(id: UUID) async throws {
        try await rules.delete(id: id)
    }
}

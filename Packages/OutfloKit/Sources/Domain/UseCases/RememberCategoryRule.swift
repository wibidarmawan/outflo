//
//  RememberCategoryRule.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Stores or updates a learned category rule for a label and kind (spec 6.3).
public struct RememberCategoryRule: Sendable {
    private let rules: any CategoryRuleRepository
    private let categories: any CategoryRepository

    /// Creates the use case.
    public init(rules: any CategoryRuleRepository, categories: any CategoryRepository) {
        self.rules = rules
        self.categories = categories
    }

    /// Upserts a rule for `suggestion`, preserving the existing rule's id when one matches.
    /// - Throws: `DomainError.notFound` for an unknown category, or `.categoryKindMismatch` when its kind differs.
    @discardableResult
    public func callAsFunction(_ suggestion: CategoryRuleSuggestion) async throws -> CategoryRule {
        guard let category = try await categories.all().first(where: { $0.id == suggestion.categoryID }) else {
            throw DomainError.notFound
        }
        guard category.kind == suggestion.kind else {
            throw DomainError.categoryKindMismatch
        }

        let existing = try await rules.all().first { $0.matches(label: suggestion.label, kind: suggestion.kind) }
        let rule: CategoryRule
        if var matched = existing {
            matched.categoryID = suggestion.categoryID
            rule = matched
        } else {
            rule = CategoryRule(label: suggestion.label, kind: suggestion.kind, categoryID: suggestion.categoryID)
        }
        try await rules.save(rule)
        return rule
    }
}

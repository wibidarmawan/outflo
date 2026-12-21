//
//  SuggestCategoryRule.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Decides whether saving an edited transaction should offer to remember a category rule (spec 6.3).
public struct SuggestCategoryRule: Sendable {
    private let rules: any CategoryRuleRepository

    /// Creates the use case.
    public init(rules: any CategoryRuleRepository) {
        self.rules = rules
    }

    /// Returns a suggestion when a labeled transaction's category changed or its guess was confirmed
    /// and no existing rule already maps that label and kind to the chosen category.
    public func callAsFunction(before: Transaction, after: Transaction) async throws -> CategoryRuleSuggestion? {
        guard let rawLabel = after.label else { return nil }
        let label = rawLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty,
              let kind = after.kind?.categoryKind,
              let categoryID = after.categoryID,
              after.categoryID != before.categoryID || (before.categoryGuessed && !after.categoryGuessed)
        else {
            return nil
        }

        let existing = try await rules.all()
        if existing.contains(where: { $0.matches(label: label, kind: kind) && $0.categoryID == categoryID }) {
            return nil
        }

        return CategoryRuleSuggestion(label: label, kind: kind, categoryID: categoryID)
    }
}

//
//  ResolveCategory.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Outcome of resolving a notification label to a stored category.
public enum CategoryResolution: Equatable, Sendable {
    /// A stored category was chosen; `guessed` is true when resolution fell back to Other.
    case category(id: UUID, guessed: Bool)
    /// This kind's Other preset is not stored yet, so legacy intake rules still apply.
    case presetsNotApplied
}

/// Resolves a notification or receipt label using learned rules, the myBCA table, and Other (spec 6.3).
public struct ResolveCategory: Sendable {
    private let categories: any CategoryRepository
    private let rules: any CategoryRuleRepository

    /// Creates the use case.
    public init(categories: any CategoryRepository, rules: any CategoryRuleRepository) {
        self.categories = categories
        self.rules = rules
    }

    /// Resolves `label` for `kind`, or returns `.presetsNotApplied` if `kind`'s Other does not exist.
    public func callAsFunction(label: String, kind: CategoryKind) async throws -> CategoryResolution {
        let storedCategories = try await categories.all()
        guard let other = storedCategories.first(where: { $0.kind == kind && $0.isOther }) else {
            return .presetsNotApplied
        }

        let storedRules = try await rules.all()
        if let rule = storedRules.first(where: { $0.matches(label: label, kind: kind) }),
           let matched = storedCategories.first(where: { $0.id == rule.categoryID && $0.kind == kind })
        {
            return .category(id: matched.id, guessed: false)
        }

        if kind == .expense,
           let presetKey = CategoryPresets.presetKey(forBCALabel: label),
           let preset = storedCategories.first(where: { $0.kind == .expense && $0.presetKey == presetKey })
        {
            return .category(id: preset.id, guessed: false)
        }

        return .category(id: other.id, guessed: true)
    }
}

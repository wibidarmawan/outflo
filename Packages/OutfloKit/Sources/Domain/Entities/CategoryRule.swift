//
//  CategoryRule.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// A learned mapping from a notification or receipt label to one of the owner's categories.
public struct CategoryRule: Equatable, Identifiable, Sendable {
    public let id: UUID
    /// The trimmed source label, keeping its original casing.
    public let label: String
    /// Whether this rule applies to expenses or income.
    public let kind: CategoryKind
    /// The target category's identifier.
    public var categoryID: UUID

    /// Creates a rule, trimming leading and trailing whitespace from `label`.
    public init(id: UUID = UUID(), label: String, kind: CategoryKind, categoryID: UUID) {
        self.id = id
        self.label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        self.kind = kind
        self.categoryID = categoryID
    }

    /// Whether this rule applies to `label` and `kind`, ignoring edge spaces and case.
    public func matches(label: String, kind: CategoryKind) -> Bool {
        guard self.kind == kind else { return false }
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return self.label.caseInsensitiveCompare(trimmed) == .orderedSame
    }
}

/// A candidate rule offered to the owner after changing a labeled transaction's category.
public struct CategoryRuleSuggestion: Equatable, Sendable {
    /// The trimmed label to remember.
    public let label: String
    /// The transaction's category kind.
    public let kind: CategoryKind
    /// The category chosen by the owner.
    public let categoryID: UUID

    /// Creates a rule suggestion.
    public init(label: String, kind: CategoryKind, categoryID: UUID) {
        self.label = label
        self.kind = kind
        self.categoryID = categoryID
    }

    /// Whether `transaction` is a pending row of the same kind and label not yet in `categoryID`, or still guessed there.
    func matchesPending(_ transaction: Transaction) -> Bool {
        guard transaction.status == .pending,
              transaction.kind?.categoryKind == kind,
              transaction.categoryID != categoryID || transaction.categoryGuessed,
              let rawLabel = transaction.label
        else {
            return false
        }
        let trimmed = rawLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed.caseInsensitiveCompare(target) == .orderedSame
    }
}

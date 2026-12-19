//
//  AddCategory.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Adds a category the owner created.
public struct AddCategory: Sendable {
    private let categories: any CategoryRepository

    /// Creates the use case.
    public init(categories: any CategoryRepository) {
        self.categories = categories
    }

    /// Creates a user category of `kind` with the next catalog style.
    /// - Throws: `DomainError.duplicateCategoryName` when a category of `kind` has the name, ignoring case.
    public func callAsFunction(name: String, kind: CategoryKind) async throws -> Category {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let existing = try await categories.all()
        guard !existing.contains(where: { $0.kind == kind && $0.isNamed(trimmedName) }) else {
            throw DomainError.duplicateCategoryName
        }
        let style = CategoryCatalog.style(forName: trimmedName, existing: existing)
        let category = Category(
            name: trimmedName,
            origin: .user,
            colorKey: style.colorKey,
            symbolName: style.symbolName,
            kind: kind
        )
        try await categories.save(category)
        return category
    }
}

//
//  ReadReceipt.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Reads a receipt's images into a suggested expense, with the category learned for its store (spec 6.5).
public struct ReadReceipt: Sendable {
    private let recognizer: any ReceiptTextRecognizing
    private let extract: ExtractReceipt
    private let categories: any CategoryRepository
    private let rules: any CategoryRuleRepository

    /// Creates the use case.
    public init(
        recognizer: any ReceiptTextRecognizing,
        extract: ExtractReceipt,
        categories: any CategoryRepository,
        rules: any CategoryRuleRepository
    ) {
        self.recognizer = recognizer
        self.extract = extract
        self.categories = categories
        self.rules = rules
    }

    /// Returns what could be read. A page or category lookup that fails is left out, so the form can still open.
    /// - Parameter images: The receipt's pages, in order.
    public func callAsFunction(images: [Data]) async -> ReceiptSuggestion {
        var rows: [String] = []
        for image in images {
            rows += (try? await recognizer.rows(in: image)) ?? []
        }
        let suggestion = extract(rows: rows)
        return ReceiptSuggestion(
            amount: suggestion.amount,
            store: suggestion.store,
            date: suggestion.date,
            categoryID: await learnedCategoryID(for: suggestion.store)
        )
    }

    /// The stored expense category a learned rule gives `store`. There is no fallback to Other.
    private func learnedCategoryID(for store: String?) async -> UUID? {
        guard
            let store,
            let rule = try? await rules.all().first(where: { $0.matches(label: store, kind: .expense) }),
            let storedCategories = try? await categories.all()
        else {
            return nil
        }
        return storedCategories.first { $0.id == rule.categoryID && $0.kind == .expense }?.id
    }
}

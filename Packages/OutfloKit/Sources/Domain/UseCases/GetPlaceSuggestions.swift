//
//  GetPlaceSuggestions.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Suggests place names used before with a category.
public struct GetPlaceSuggestions: Sendable {
    /// The most suggestions returned.
    public static let maximumCount = 5

    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Returns trimmed, non-empty places for `categoryID`, most frequent first.
    public func callAsFunction(categoryID: UUID) async throws -> [String] {
        let places = try await transactions.all()
            .filter { $0.categoryID == categoryID }
            .compactMap { $0.place?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let counts = Dictionary(places.map { ($0, 1) }, uniquingKeysWith: +)
        return counts
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(Self.maximumCount)
            .map(\.key)
    }
}

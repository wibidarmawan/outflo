//
//  FilterByCategory.swift
//  Domain
//
//  Created by Wibi Darmawan on 29/12/26.
//

import Foundation

/// Leaves hidden categories out of a list of transactions and totals the rest.
public struct FilterByCategory: Sendable {
    /// Creates the use case.
    public init() {}

    /// Returns the visible transactions, their total and a total per category.
    /// - Parameters:
    ///   - categories: the stored categories; a transaction whose category isn't among them counts as uncategorized.
    ///   - hiddenCategoryIDs: the categories to leave out; nil stands for uncategorized transactions.
    public func callAsFunction(
        _ transactions: [Transaction],
        categories: [Category],
        hiding hiddenCategoryIDs: Set<UUID?>
    ) -> CategoryFilterResult {
        let categoriesByID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        /// The stored category's id; nil when there is none or it was deleted.
        func key(_ transaction: Transaction) -> UUID? {
            transaction.categoryID.flatMap { categoriesByID[$0]?.id }
        }

        let visible = transactions.filter { !hiddenCategoryIDs.contains(key($0)) }
        let grandTotal = sum(transactions)
        let categoryTotals = Dictionary(grouping: transactions, by: key)
            .map { id, grouped in
                let total = sum(grouped)
                let category = id.flatMap { categoriesByID[$0] }
                return CategoryTotal(category: category, total: total, share: fraction(total, of: grandTotal))
            }
            .sorted { lhs, rhs in
                lhs.total != rhs.total ? lhs.total > rhs.total : (lhs.category?.name ?? "") < (rhs.category?.name ?? "")
            }
        return CategoryFilterResult(transactions: visible, total: sum(visible), categories: categoryTotals)
    }

    // MARK: - Arithmetic

    private func sum(_ transactions: [Transaction]) -> Decimal {
        transactions.reduce(0) { $0 + ($1.amount ?? 0) }
    }

    private func fraction(_ part: Decimal, of whole: Decimal) -> Double {
        guard whole > 0 else {
            return 0
        }
        return NSDecimalNumber(decimal: part / whole).doubleValue
    }
}

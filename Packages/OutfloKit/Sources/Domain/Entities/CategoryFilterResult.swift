//
//  CategoryFilterResult.swift
//  Domain
//
//  Created by Wibi Darmawan on 29/12/26.
//

import Foundation

/// A list of transactions after some categories were hidden.
public struct CategoryFilterResult: Equatable, Sendable {
    /// The visible transactions, in their original order.
    public let transactions: [Transaction]
    /// Sum of the visible transactions.
    public let total: Decimal
    /// Totals of every category in the list, hidden ones included, highest first.
    public let categories: [CategoryTotal]

    /// Creates a result.
    public init(transactions: [Transaction], total: Decimal, categories: [CategoryTotal]) {
        self.transactions = transactions
        self.total = total
        self.categories = categories
    }
}

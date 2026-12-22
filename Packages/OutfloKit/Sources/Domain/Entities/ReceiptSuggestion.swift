//
//  ReceiptSuggestion.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// What a scanned receipt suggests for a new expense. The owner checks it before anything is saved.
public struct ReceiptSuggestion: Equatable, Sendable {
    /// The total, or nil when it couldn't be read with confidence.
    public let amount: Decimal?
    /// The store or recipient name.
    public let store: String?
    /// The printed date, or the time of the scan when none was found.
    public let date: Date
    /// The category learned for this store.
    public let categoryID: UUID?

    /// Creates a suggestion.
    public init(amount: Decimal?, store: String?, date: Date, categoryID: UUID?) {
        self.amount = amount
        self.store = store
        self.date = date
        self.categoryID = categoryID
    }
}

//
//  GetReviewCounts.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// How much is pending in the Review queue, across all months.
public struct ReviewCounts: Equatable, Sendable {
    /// Pending transactions that aren't possible promos (the badge number).
    public let waiting: Int
    /// Pending transactions flagged as possible promos.
    public let promos: Int

    /// Creates the counts.
    public init(waiting: Int = 0, promos: Int = 0) {
        self.waiting = waiting
        self.promos = promos
    }
}

/// Counts what the Review queue holds, for the badges and the row that opens Review.
public struct GetReviewCounts: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Returns the pending transactions, with possible promos counted apart.
    public func callAsFunction() async throws -> ReviewCounts {
        let pending = try await transactions.all().filter { $0.status == .pending }
        let promoCount = pending.count(where: \.possiblePromo)
        return ReviewCounts(waiting: pending.count - promoCount, promos: promoCount)
    }
}

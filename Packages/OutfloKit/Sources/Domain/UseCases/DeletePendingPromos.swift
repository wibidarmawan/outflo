//
//  DeletePendingPromos.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Deletes every pending transaction flagged as a possible promo in one write.
public struct DeletePendingPromos: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Deletes all pending possible-promo transactions and returns how many were removed.
    public func callAsFunction() async throws -> Int {
        let promoIDs = try await transactions.all()
            .filter { $0.status == .pending && $0.possiblePromo }
            .map(\.id)
        guard !promoIDs.isEmpty else {
            return 0
        }
        try await transactions.deleteAll(ids: promoIDs)
        return promoIDs.count
    }
}

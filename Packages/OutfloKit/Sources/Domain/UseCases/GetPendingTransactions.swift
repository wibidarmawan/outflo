//
//  GetPendingTransactions.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Lists the Review queue: unrecognized first, then unknown kind, then possible duplicates, then missing wallet, then guessed categories, then newest first.
public struct GetPendingTransactions: Sendable {
    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Returns every pending transaction in Review order.
    public func callAsFunction() async throws -> [Transaction] {
        try await transactions.all()
            .filter { $0.status == .pending }
            .sorted(by: Self.reviewOrder)
    }

    private static func reviewOrder(_ lhs: Transaction, _ rhs: Transaction) -> Bool {
        let lhsUnrecognized = lhs.parseResult == .unrecognized
        let rhsUnrecognized = rhs.parseResult == .unrecognized
        if lhsUnrecognized != rhsUnrecognized {
            return lhsUnrecognized
        }
        let lhsUnknownKind = lhs.kind == nil
        let rhsUnknownKind = rhs.kind == nil
        if lhsUnknownKind != rhsUnknownKind {
            return lhsUnknownKind
        }
        if lhs.possibleDuplicate != rhs.possibleDuplicate {
            return lhs.possibleDuplicate
        }
        let lhsMissingWallet = lhs.walletID == nil
        let rhsMissingWallet = rhs.walletID == nil
        if lhsMissingWallet != rhsMissingWallet {
            return lhsMissingWallet
        }
        if lhs.categoryGuessed != rhs.categoryGuessed {
            return lhs.categoryGuessed
        }
        return lhs.date > rhs.date
    }
}

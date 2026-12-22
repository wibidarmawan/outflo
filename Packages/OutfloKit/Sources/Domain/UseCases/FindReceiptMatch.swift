//
//  FindReceiptMatch.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Finds the notification that already recorded the payment on a scanned receipt (spec 6.5).
public struct FindReceiptMatch: Sendable {
    /// The repository's range leaves out its end, so it reaches a little past the window's edge.
    private static let rangeEndMargin: TimeInterval = 1

    private let transactions: any TransactionRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository) {
        self.transactions = transactions
    }

    /// Returns the closest notification expense with the same amount, or nil when none is near enough.
    public func callAsFunction(amount: Decimal, date: Date) async throws -> Transaction? {
        let start = date.addingTimeInterval(-ReceiptRules.receiptMatchWindow)
        let end = date.addingTimeInterval(ReceiptRules.receiptMatchWindow + Self.rangeEndMargin)
        return try await transactions.transactions(from: start, to: end)
            .filter { isMatch($0, amount: amount, date: date) }
            .min { first, second in
                let firstGap = gap(first, date)
                let secondGap = gap(second, date)
                return firstGap == secondGap ? first.id.uuidString < second.id.uuidString : firstGap < secondGap
            }
    }

    private func isMatch(_ transaction: Transaction, amount: Decimal, date: Date) -> Bool {
        transaction.source == .notification
            && transaction.kind == .expense
            && !transaction.possiblePromo
            && transaction.amount == amount
            && gap(transaction, date) <= ReceiptRules.receiptMatchWindow
    }

    private func gap(_ transaction: Transaction, _ date: Date) -> TimeInterval {
        abs(transaction.date.timeIntervalSince(date))
    }
}

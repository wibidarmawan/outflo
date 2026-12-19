//
//  GetTransactions.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Lists one month's transactions, newest first.
public struct GetTransactions: Sendable {
    private let transactions: any TransactionRepository
    private let calendar: Calendar

    /// Creates the use case.
    /// - Parameter calendar: decides where months start and end (the device time zone in the app).
    public init(transactions: any TransactionRepository, calendar: Calendar) {
        self.transactions = transactions
        self.calendar = calendar
    }

    /// Returns the transactions in the month containing `date`, newest first.
    public func callAsFunction(monthContaining date: Date) async throws -> [Transaction] {
        guard let month = calendar.dateInterval(of: .month, for: date) else {
            return []
        }
        return try await transactions.transactions(from: month.start, to: month.end)
            .sorted { $0.date > $1.date }
    }
}

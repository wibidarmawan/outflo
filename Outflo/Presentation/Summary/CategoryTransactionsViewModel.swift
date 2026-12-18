//
//  CategoryTransactionsViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Observation
import os

/// Which transactions a Summary drill-in lists.
enum TransactionScope: Hashable {
    /// One category's transactions in the month starting at `monthStart`; a nil id means uncategorized.
    case category(id: UUID?, monthStart: Date)
    /// One day's transactions; `day` is the start of the day.
    case day(Date)
}

/// State for the list a Summary slice, bar or row opens.
@Observable
@MainActor
final class CategoryTransactionsViewModel {
    // MARK: - Types

    /// A transaction with its category, ready to draw.
    struct Row: Identifiable, Equatable {
        let transaction: Transaction
        let category: Domain.Category?

        var id: UUID { transaction.id }
    }

    // MARK: - State

    /// The transactions in scope, newest first. Only those with an amount, so they add up to the Summary total.
    private(set) var rows: [Row] = []
    /// False until the first load finishes, so the empty state does not flash.
    private(set) var hasLoaded = false

    @ObservationIgnored private let scope: TransactionScope
    @ObservationIgnored private let getTransactions: GetTransactions
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let changes: StoreChangeSignal
    @ObservationIgnored private let calendar: Calendar
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "CategoryTransactionsViewModel")

    // MARK: - Init

    /// Creates the view model.
    /// - Parameter calendar: decides which day a transaction belongs to.
    init(
        scope: TransactionScope,
        getTransactions: GetTransactions,
        getCategories: GetCategories,
        changes: StoreChangeSignal,
        calendar: Calendar = .current
    ) {
        self.scope = scope
        self.getTransactions = getTransactions
        self.getCategories = getCategories
        self.changes = changes
        self.calendar = calendar
    }

    // MARK: - Actions

    /// Loads the transactions in scope.
    func load() async {
        do {
            let transactions = try await getTransactions(monthContaining: monthDate)
            let categoriesByID = Dictionary(try await getCategories().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            rows = transactions
                .filter { $0.amount != nil && isInScope($0) }
                .map { Row(transaction: $0, category: $0.categoryID.flatMap { categoriesByID[$0] }) }
            hasLoaded = true
        } catch {
            Self.logger.error("Transactions failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Reloads after every store save until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in changes.changes() {
            await load()
        }
    }

    // MARK: - Helpers

    private var monthDate: Date {
        switch scope {
        case .category(_, let monthStart): monthStart
        case .day(let day): day
        }
    }

    private func isInScope(_ transaction: Transaction) -> Bool {
        switch scope {
        case .category(let id, _): transaction.categoryID == id
        case .day(let day): calendar.isDate(transaction.date, inSameDayAs: day)
        }
    }
}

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

/// Which transactions a Summary drill-in lists: only counted ones of the Summary's kind.
enum TransactionScope: Hashable {
    /// One category's transactions in the month starting at `monthStart`; a nil id means uncategorized.
    case category(id: UUID?, monthStart: Date, kind: CategoryKind)
    /// One day's transactions; `day` is the start of the day.
    case day(Date, kind: CategoryKind)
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

    /// The transactions in scope, newest first. Only counted ones of the scope's kind, so they add up to the Summary total.
    private(set) var rows: [Row] = []
    /// False until the first load finishes, so the empty state does not flash.
    private(set) var hasLoaded = false
    /// Every wallet by id, for the rows' wallet names.
    private(set) var walletsByID: [UUID: Wallet] = [:]

    @ObservationIgnored private let scope: TransactionScope
    @ObservationIgnored private let getTransactions: GetTransactions
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let getWallets: GetWallets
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
        getWallets: GetWallets,
        changes: StoreChangeSignal,
        calendar: Calendar = .current
    ) {
        self.scope = scope
        self.getTransactions = getTransactions
        self.getCategories = getCategories
        self.getWallets = getWallets
        self.changes = changes
        self.calendar = calendar
    }

    // MARK: - Derived

    /// False for an adjustment, which can only be deleted; every other row opens the edit sheet.
    func canEdit(_ transaction: Transaction) -> Bool {
        transaction.canBeEdited
    }

    // MARK: - Actions

    /// Loads the transactions in scope.
    func load() async {
        await loadWallets()
        do {
            let transactions = try await getTransactions(monthContaining: monthDate)
            let categoriesByID = Dictionary(try await getCategories().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            rows = transactions
                .filter { $0.isCounted && $0.kind?.categoryKind == kind && isInScope($0) }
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

    /// Loads every wallet for the rows' wallet names; on failure the rows show without them.
    private func loadWallets() async {
        do {
            let wallets = try await getWallets()
            walletsByID = Dictionary(wallets.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            walletsByID = [:]
            Self.logger.error("Wallets failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private var monthDate: Date {
        switch scope {
        case .category(_, let monthStart, _): monthStart
        case .day(let day, _): day
        }
    }

    private var kind: CategoryKind {
        switch scope {
        case .category(_, _, let kind), .day(_, let kind): kind
        }
    }

    private func isInScope(_ transaction: Transaction) -> Bool {
        switch scope {
        case .category(let id, _, _): transaction.categoryID == id
        case .day(let day, _): calendar.isDate(transaction.date, inSameDayAs: day)
        }
    }
}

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
    /// Hidden categories are left out.
    private(set) var rows: [Row] = []
    /// False until the first load finishes, so the empty state does not flash.
    private(set) var hasLoaded = false
    /// Every wallet by id, for the rows' wallet names.
    private(set) var walletsByID: [UUID: Wallet] = [:]
    /// Sum of `rows`.
    private(set) var total: Decimal = 0
    /// How many transactions are in scope, hidden ones included.
    private(set) var transactionCount = 0
    /// Every category in scope with its total, highest first, hidden ones included.
    private(set) var categoryTotals: [CategoryTotal] = []
    /// The categories the owner unselected; nil stands for uncategorized.
    private var hiddenCategoryIDs: Set<UUID?> = []

    @ObservationIgnored private var transactionsInScope: [Transaction] = []
    @ObservationIgnored private var categories: [Domain.Category] = []

    @ObservationIgnored private let scope: TransactionScope
    @ObservationIgnored private let expectsFilter: Bool
    @ObservationIgnored private let getTransactions: GetTransactions
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let getWallets: GetWallets
    @ObservationIgnored private let filterByCategory: FilterByCategory
    @ObservationIgnored private let changes: StoreChangeSignal
    @ObservationIgnored private let calendar: Calendar
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "CategoryTransactionsViewModel")

    // MARK: - Init

    /// Creates the view model.
    /// - Parameters:
    ///   - expectsFilter: whether the day is known to have several categories, so the filter button shows before the first load.
    ///   - calendar: decides which day a transaction belongs to.
    init(
        scope: TransactionScope,
        expectsFilter: Bool,
        getTransactions: GetTransactions,
        getCategories: GetCategories,
        getWallets: GetWallets,
        filterByCategory: FilterByCategory,
        changes: StoreChangeSignal,
        calendar: Calendar = .current
    ) {
        self.scope = scope
        self.expectsFilter = expectsFilter
        self.getTransactions = getTransactions
        self.getCategories = getCategories
        self.getWallets = getWallets
        self.filterByCategory = filterByCategory
        self.changes = changes
        self.calendar = calendar
    }

    // MARK: - Derived

    /// False for an adjustment, which can only be deleted; every other row opens the edit sheet.
    func canEdit(_ transaction: Transaction) -> Bool {
        transaction.canBeEdited
    }

    /// True while at least one category in scope is hidden.
    var isFiltered: Bool {
        selectedCategoryCount < categoryTotals.count
    }

    /// How many categories in scope are visible.
    var selectedCategoryCount: Int {
        categoryTotals.count(where: isSelected)
    }

    /// True for a day that has transactions, also while all of them are hidden.
    var showsTotal: Bool {
        isDay && transactionCount > 0
    }

    /// True for a day with a choice of categories. It stays true while one is hidden, or that one could not be shown again.
    var canFilter: Bool {
        guard hasLoaded else {
            return isDay && expectsFilter
        }
        return isDay && (categoryTotals.count > 1 || isFiltered)
    }

    /// True while the transactions of `item`'s category are visible.
    func isSelected(_ item: CategoryTotal) -> Bool {
        !hiddenCategoryIDs.contains(item.category?.id)
    }

    // MARK: - Actions

    /// Loads the transactions in scope.
    func load() async {
        await loadWallets()
        do {
            let transactions = try await getTransactions(monthContaining: monthDate)
            categories = try await getCategories()
            transactionsInScope = transactions.filter { $0.isCounted && $0.kind?.categoryKind == kind && isInScope($0) }
            applyFilter()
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

    /// Hides or shows the transactions of `item`'s category.
    func toggle(_ item: CategoryTotal) {
        hiddenCategoryIDs.formSymmetricDifference([item.category?.id])
        applyFilter()
    }

    /// Selects every category, or unselects all of them when none is hidden.
    func toggleAll() {
        guard !isFiltered else {
            selectAll()
            return
        }
        hiddenCategoryIDs = Set(categoryTotals.map { $0.category?.id })
        applyFilter()
    }

    /// Shows every category again.
    func selectAll() {
        hiddenCategoryIDs = []
        applyFilter()
    }

    // MARK: - Helpers

    /// Works out what is visible from the loaded transactions and the hidden categories.
    private func applyFilter() {
        let result = filterByCategory(transactionsInScope, categories: categories, hiding: hiddenCategoryIDs)
        let categoriesByID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        rows = result.transactions.map { Row(transaction: $0, category: $0.categoryID.flatMap { categoriesByID[$0] }) }
        total = result.total
        transactionCount = transactionsInScope.count
        categoryTotals = result.categories
    }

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

    private var isDay: Bool {
        switch scope {
        case .category: false
        case .day: true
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

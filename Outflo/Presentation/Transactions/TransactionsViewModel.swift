//
//  TransactionsViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for the Transactions tab: one month's transactions grouped by day, newest first.
@Observable
@MainActor
final class TransactionsViewModel {
    // MARK: - Types

    /// One day's transactions, newest first.
    struct DaySection: Identifiable, Equatable {
        /// The start of the day.
        let day: Date
        let transactions: [Transaction]

        var id: Date { day }
    }

    // MARK: - State

    /// The first moment of the month shown.
    private(set) var month: Date
    /// The month's days with transactions, newest first.
    private(set) var sections: [DaySection] = []
    /// False until the first load finishes, so the empty state does not flash.
    private(set) var hasLoaded = false
    /// Every wallet by id, for the rows' wallet names and transfer titles.
    private(set) var walletsByID: [UUID: Wallet] = [:]
    /// Who owes by item id, for the rows' loan and repayment titles.
    private(set) var moneyOwedNames: [UUID: String] = [:]
    /// True after a delete was refused because the loan was already repaid.
    var isShowingDeleteRefusal = false
    /// Categories by id, to draw each row's icon and name.
    @ObservationIgnored private var categoriesByID: [UUID: Domain.Category] = [:]
    /// The current month at the last refresh, to notice when a new month begins.
    @ObservationIgnored private var lastCurrentMonth: Date

    @ObservationIgnored private let getTransactions: GetTransactions
    @ObservationIgnored private let deleteTransaction: DeleteTransaction
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let getWallets: GetWallets
    @ObservationIgnored private let getMoneyOwed: GetMoneyOwed
    @ObservationIgnored private let changes: StoreChangeSignal
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: @Sendable () -> Date
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "TransactionsViewModel")

    // MARK: - Init

    /// Creates the view model on the current month.
    /// - Parameters:
    ///   - calendar: decides month and day boundaries; the same calendar the use cases use.
    ///   - now: decides the current month.
    init(
        getTransactions: GetTransactions,
        deleteTransaction: DeleteTransaction,
        getCategories: GetCategories,
        getWallets: GetWallets,
        getMoneyOwed: GetMoneyOwed,
        changes: StoreChangeSignal,
        calendar: Calendar = .current,
        now: @escaping @Sendable () -> Date
    ) {
        self.getTransactions = getTransactions
        self.deleteTransaction = deleteTransaction
        self.getCategories = getCategories
        self.getWallets = getWallets
        self.getMoneyOwed = getMoneyOwed
        self.changes = changes
        self.calendar = calendar
        self.now = now
        let currentMonth = Self.monthStart(of: now(), in: calendar)
        month = currentMonth
        lastCurrentMonth = currentMonth
    }

    // MARK: - Derived

    /// False on the current month: the future has no transactions.
    var canGoToNextMonth: Bool {
        month < Self.monthStart(of: now(), in: calendar)
    }

    /// The category of `transaction`, or nil when it is uncategorized.
    func category(for transaction: Transaction) -> Domain.Category? {
        transaction.categoryID.flatMap { categoriesByID[$0] }
    }

    /// False for an adjustment, which can only be deleted; every other row opens the edit sheet.
    func canEdit(_ transaction: Transaction) -> Bool {
        transaction.canBeEdited
    }

    // MARK: - Actions

    /// Loads the month shown.
    func load() async {
        let requestedMonth = month
        await loadWallets()
        await loadMoneyOwedNames()
        do {
            let categories = try await getCategories()
            let transactions = try await getTransactions(monthContaining: requestedMonth)
            // The owner may have stepped to another month while this one loaded.
            guard requestedMonth == month else {
                return
            }
            categoriesByID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            sections = groupByDay(transactions)
            hasLoaded = true
        } catch {
            Self.logger.error("Transactions failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Loads the month shown, first moving to a new current month when the old current month was on screen.
    func refresh() async {
        followCurrentMonth()
        await load()
    }

    /// Deletes one transaction and reloads.
    func delete(_ id: UUID) async {
        do {
            try await deleteTransaction(id: id)
        } catch DomainError.moneyOwedBelowZero {
            isShowingDeleteRefusal = true
        } catch {
            Self.logger.error("Delete failed: \(error.localizedDescription, privacy: .public)")
        }
        await load()
    }

    /// Steps back one month and loads it.
    func previousMonth() async {
        guard let previous = calendar.date(byAdding: .month, value: -1, to: month) else {
            return
        }
        month = previous
        await load()
    }

    /// Steps forward one month and loads it; does nothing on the current month.
    func nextMonth() async {
        guard canGoToNextMonth, let next = calendar.date(byAdding: .month, value: 1, to: month) else {
            return
        }
        month = next
        await load()
    }

    /// Reloads after every store save until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in changes.changes() {
            await refresh()
        }
    }

    // MARK: - Helpers

    /// Loads who owes what for the titles of loans and repayments; on failure they read as deleted.
    private func loadMoneyOwedNames() async {
        do {
            moneyOwedNames = try await getMoneyOwed().namesByID
        } catch {
            moneyOwedNames = [:]
            Self.logger.error("Money owed failed: \(error.localizedDescription, privacy: .public)")
        }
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

    /// A new month began while the app stayed open: a screen on the old current month moves on; a browsed month stays.
    private func followCurrentMonth() {
        let currentMonth = Self.monthStart(of: now(), in: calendar)
        defer { lastCurrentMonth = currentMonth }
        guard currentMonth != lastCurrentMonth, month == lastCurrentMonth else {
            return
        }
        month = currentMonth
    }

    /// Groups newest-first transactions by calendar day, keeping their order.
    private func groupByDay(_ transactions: [Transaction]) -> [DaySection] {
        let sorted = transactions.sorted { $0.date > $1.date }
        var sections: [DaySection] = []
        for transaction in sorted {
            let day = calendar.startOfDay(for: transaction.date)
            if let last = sections.last, last.day == day {
                sections[sections.count - 1] = DaySection(day: day, transactions: last.transactions + [transaction])
            } else {
                sections.append(DaySection(day: day, transactions: [transaction]))
            }
        }
        return sections
    }

    private static func monthStart(of date: Date, in calendar: Calendar) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date
    }
}

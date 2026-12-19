//
//  ReviewViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for the Review tab: every pending transaction, unrecognized first, then newest first.
@Observable
@MainActor
final class ReviewViewModel {
    // MARK: - State

    /// The pending transactions in Review order.
    private(set) var rows: [Transaction] = []
    /// False until the first load finishes, so the empty state does not flash.
    private(set) var hasLoaded = false
    /// Every wallet by id, for the rows' wallet names and transfer titles.
    private(set) var walletsByID: [UUID: Wallet] = [:]
    /// Categories by id, to draw each row's icon and name.
    @ObservationIgnored private var categoriesByID: [UUID: Domain.Category] = [:]

    @ObservationIgnored private let getPendingTransactions: GetPendingTransactions
    @ObservationIgnored private let confirmTransaction: ConfirmTransaction
    @ObservationIgnored private let confirmAllPendingTransactions: ConfirmAllPendingTransactions
    @ObservationIgnored private let deleteTransaction: DeleteTransaction
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let getWallets: GetWallets
    @ObservationIgnored private let updateBadge: @MainActor (Int) async -> Void
    @ObservationIgnored private let getPendingCount: GetPendingCount
    @ObservationIgnored private let changes: StoreChangeSignal
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "ReviewViewModel")

    // MARK: - Init

    /// Creates the view model.
    /// - Parameter updateBadge: sets the app icon badge to the pending count after every change.
    init(
        getPendingTransactions: GetPendingTransactions,
        confirmTransaction: ConfirmTransaction,
        confirmAllPendingTransactions: ConfirmAllPendingTransactions,
        deleteTransaction: DeleteTransaction,
        getCategories: GetCategories,
        getWallets: GetWallets,
        updateBadge: @escaping @MainActor (Int) async -> Void,
        getPendingCount: GetPendingCount,
        changes: StoreChangeSignal
    ) {
        self.getPendingTransactions = getPendingTransactions
        self.confirmTransaction = confirmTransaction
        self.confirmAllPendingTransactions = confirmAllPendingTransactions
        self.deleteTransaction = deleteTransaction
        self.getCategories = getCategories
        self.getWallets = getWallets
        self.updateBadge = updateBadge
        self.getPendingCount = getPendingCount
        self.changes = changes
    }

    // MARK: - Derived

    /// How many rows "Confirm All" would confirm (recognized rows with an amount).
    var confirmableCount: Int {
        rows.count(where: \.canBeConfirmedInBulk)
    }

    /// The category of `transaction`, or nil when it is uncategorized.
    func category(for transaction: Transaction) -> Domain.Category? {
        transaction.categoryID.flatMap { categoriesByID[$0] }
    }

    /// True when a swipe may confirm the row as it is; a row without an amount must be opened first.
    func canQuickConfirm(_ transaction: Transaction) -> Bool {
        transaction.canBeConfirmed
    }

    /// False for an adjustment, which can only be deleted; every other row opens the form.
    func canEdit(_ transaction: Transaction) -> Bool {
        transaction.canBeEdited
    }

    // MARK: - Actions

    /// Loads the queue.
    func load() async {
        await loadWallets()
        do {
            let categories = try await getCategories()
            categoriesByID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            rows = try await getPendingTransactions()
            hasLoaded = true
        } catch {
            Self.logger.error("Review queue failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Confirms one transaction as it is.
    func confirm(_ id: UUID) async {
        await perform("Confirm") {
            try await confirmTransaction(id: id)
        }
    }

    /// Confirms every recognized transaction; unrecognized ones stay.
    func confirmAll() async {
        await perform("Confirm all") {
            _ = try await confirmAllPendingTransactions()
        }
    }

    /// Deletes one transaction.
    func delete(_ id: UUID) async {
        await perform("Delete") {
            try await deleteTransaction(id: id)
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

    /// Runs `change`, then reloads the queue and the badge whether or not it succeeded.
    private func perform(_ name: String, _ change: () async throws -> Void) async {
        do {
            try await change()
        } catch {
            Self.logger.error("\(name, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        }
        await load()
        await refreshBadge()
    }

    private func refreshBadge() async {
        do {
            let pendingCount = try await getPendingCount()
            await updateBadge(pendingCount)
        } catch {
            Self.logger.error("Pending count failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}

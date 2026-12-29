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

/// State for the Review screen: every pending transaction, unrecognized first, then newest first.
@Observable
@MainActor
final class ReviewViewModel {
    // MARK: - State

    /// Suggested transfer matches found among pending notifications, newest first.
    private(set) var matches: [TransferMatch] = []
    /// The pending transactions in Review order, excluding matched rows and possible promos.
    private(set) var rows: [Transaction] = []
    /// Pending transactions flagged as possible promos, shown in a collapsed group.
    private(set) var promoRows: [Transaction] = []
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

    @ObservationIgnored private let getPendingTransactions: GetPendingTransactions
    @ObservationIgnored private let confirmTransaction: ConfirmTransaction
    @ObservationIgnored private let confirmAllPendingTransactions: ConfirmAllPendingTransactions
    @ObservationIgnored private let deleteTransaction: DeleteTransaction
    @ObservationIgnored private let findTransferMatches: FindTransferMatches
    @ObservationIgnored private let mergeTransferMatch: MergeTransferMatch
    @ObservationIgnored private let dismissTransferMatch: DismissTransferMatch
    @ObservationIgnored private let deletePendingPromos: DeletePendingPromos
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let getWallets: GetWallets
    @ObservationIgnored private let getMoneyOwed: GetMoneyOwed
    @ObservationIgnored private let updateBadge: @MainActor (Int) async -> Void
    @ObservationIgnored private let getReviewCounts: GetReviewCounts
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
        findTransferMatches: FindTransferMatches,
        mergeTransferMatch: MergeTransferMatch,
        dismissTransferMatch: DismissTransferMatch,
        deletePendingPromos: DeletePendingPromos,
        getCategories: GetCategories,
        getWallets: GetWallets,
        getMoneyOwed: GetMoneyOwed,
        updateBadge: @escaping @MainActor (Int) async -> Void,
        getReviewCounts: GetReviewCounts,
        changes: StoreChangeSignal
    ) {
        self.getPendingTransactions = getPendingTransactions
        self.confirmTransaction = confirmTransaction
        self.confirmAllPendingTransactions = confirmAllPendingTransactions
        self.deleteTransaction = deleteTransaction
        self.findTransferMatches = findTransferMatches
        self.mergeTransferMatch = mergeTransferMatch
        self.dismissTransferMatch = dismissTransferMatch
        self.deletePendingPromos = deletePendingPromos
        self.getCategories = getCategories
        self.getWallets = getWallets
        self.getMoneyOwed = getMoneyOwed
        self.updateBadge = updateBadge
        self.getReviewCounts = getReviewCounts
        self.changes = changes
    }

    // MARK: - Derived

    /// True when there are no transfer matches, regular rows, or possible promos left to review.
    var isEmpty: Bool {
        matches.isEmpty && rows.isEmpty && promoRows.isEmpty
    }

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

    /// True when `transaction` may be a transfer between own wallets and is not already in a match.
    func showsOwnTransferMark(_ transaction: Transaction) -> Bool {
        transaction.isOwnTransferCandidate && !matchedIDs.contains(transaction.id)
    }

    // MARK: - Actions

    /// Loads the queue.
    func load() async {
        await loadWallets()
        await loadMoneyOwedNames()
        let foundMatches = await loadMatches()
        do {
            let categories = try await getCategories()
            categoriesByID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let pending = try await getPendingTransactions()
            let matchedIDs = Set(foundMatches.flatMap { [$0.outgoing.id, $0.incoming.id] })
            matches = foundMatches
            promoRows = pending.filter { !matchedIDs.contains($0.id) && $0.possiblePromo }
            rows = pending.filter { !matchedIDs.contains($0.id) && !$0.possiblePromo }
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
            do {
                try await deleteTransaction(id: id)
            } catch DomainError.moneyOwedBelowZero {
                isShowingDeleteRefusal = true
            }
        }
    }

    /// Merges a transfer match into one confirmed transfer and optional fee expense.
    func merge(_ match: TransferMatch) async {
        await perform("Merge transfer") {
            try await mergeTransferMatch(match)
        }
    }

    /// Dismisses a transfer match so both rows return to the regular Review queue.
    func dismiss(_ match: TransferMatch) async {
        await perform("Dismiss transfer") {
            dismissTransferMatch(match)
        }
    }

    /// Deletes every pending transaction flagged as a possible promo.
    func deleteAllPromos() async {
        await perform("Delete promos") {
            _ = try await deletePendingPromos()
        }
    }

    /// Reloads after every store save until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in changes.changes() {
            await load()
        }
    }

    // MARK: - Helpers

    private var matchedIDs: Set<UUID> {
        Set(matches.flatMap { [$0.outgoing.id, $0.incoming.id] })
    }

    /// Loads transfer matches; on failure no match cards are shown and the rows still load.
    private func loadMatches() async -> [TransferMatch] {
        do {
            return try await findTransferMatches()
        } catch {
            Self.logger.error("Transfer matches failed: \(error.localizedDescription, privacy: .public)")
            return []
        }
    }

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
            let pendingCount = try await getReviewCounts().waiting
            await updateBadge(pendingCount)
        } catch {
            Self.logger.error("Pending count failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}

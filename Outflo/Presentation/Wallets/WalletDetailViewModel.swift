//
//  WalletDetailViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for one wallet: its balance, its history by day, and adjust, rename, source apps and delete.
@Observable
@MainActor
final class WalletDetailViewModel {
    // MARK: - Types

    /// A transaction with its category, ready to draw.
    struct Row: Identifiable, Equatable {
        let transaction: Transaction
        let category: Domain.Category?

        var id: UUID { transaction.id }
    }

    // MARK: - State

    /// The wallet with its current balance; nil before loading or after deletion.
    private(set) var balance: WalletBalance?
    /// Every transaction of the wallet by day, newest first.
    private(set) var sections: [(day: Date, rows: [Row])] = []
    /// Every wallet by id, for the rows' transfer titles.
    private(set) var walletsByID: [UUID: Wallet] = [:]
    /// Who owes by item id, for the history's loan and repayment titles.
    private(set) var moneyOwedNames: [UUID: String] = [:]
    /// The balance the owner sees in their bank app, as typed.
    var adjustText = ""

    @ObservationIgnored private let walletID: UUID
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let getWalletBalances: GetWalletBalances
    @ObservationIgnored private let getWalletTransactions: GetWalletTransactions
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let getWallets: GetWallets
    @ObservationIgnored private let getMoneyOwed: GetMoneyOwed
    @ObservationIgnored private let adjustWalletBalance: AdjustWalletBalance
    @ObservationIgnored private let renameWallet: RenameWallet
    @ObservationIgnored private let updateWalletSourceApps: UpdateWalletSourceApps
    @ObservationIgnored private let deleteWallet: DeleteWallet
    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let changes: StoreChangeSignal
    @ObservationIgnored private let calendar: Calendar
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "WalletDetailViewModel")

    // MARK: - Init

    /// Creates the view model.
    /// - Parameters:
    ///   - language: decides the adjusted balance's separators.
    ///   - calendar: decides day boundaries; the same calendar the use cases use.
    init(
        walletID: UUID,
        language: AppLanguage,
        getWalletBalances: GetWalletBalances,
        getWalletTransactions: GetWalletTransactions,
        getCategories: GetCategories,
        getWallets: GetWallets,
        getMoneyOwed: GetMoneyOwed,
        adjustWalletBalance: AdjustWalletBalance,
        renameWallet: RenameWallet,
        updateWalletSourceApps: UpdateWalletSourceApps,
        deleteWallet: DeleteWallet,
        settingsStore: AppSettingsStore,
        changes: StoreChangeSignal,
        calendar: Calendar = .current
    ) {
        self.walletID = walletID
        self.language = language
        self.getWalletBalances = getWalletBalances
        self.getWalletTransactions = getWalletTransactions
        self.getCategories = getCategories
        self.getWallets = getWallets
        self.getMoneyOwed = getMoneyOwed
        self.adjustWalletBalance = adjustWalletBalance
        self.renameWallet = renameWallet
        self.updateWalletSourceApps = updateWalletSourceApps
        self.deleteWallet = deleteWallet
        self.settingsStore = settingsStore
        self.changes = changes
        self.calendar = calendar
    }

    // MARK: - Derived

    /// True when no transaction uses the wallet.
    var canDelete: Bool {
        sections.isEmpty
    }

    /// True when the typed balance is a number of 0 or more.
    var canAdjust: Bool {
        adjustedBalance.map { $0 >= 0 } ?? false
    }

    /// False for an adjustment, which can only be deleted; every other row opens the edit sheet.
    func canEdit(_ transaction: Transaction) -> Bool {
        transaction.canBeEdited
    }

    /// True when the wallet's balance leaves out `transaction` because it is older than the opening balance.
    func isBeforeOpeningBalance(_ transaction: Transaction) -> Bool {
        balance?.wallet.isBeforeOpeningBalance(transaction.date) ?? false
    }

    /// True while the owner hides amounts on Summary, Assets & Debts and Wallets.
    var hidesAmounts: Bool {
        settingsStore.settings.hidesAmounts
    }

    private var adjustedBalance: Decimal? {
        AmountInput.parse(adjustText, language: language)
    }

    // MARK: - Actions

    /// Loads the balance, the history and the wallets.
    func load() async {
        do {
            let balances = try await getWalletBalances()
            let transactions = try await getWalletTransactions(walletID: walletID)
            let categoriesByID = Dictionary(try await getCategories().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let wallets = try await getWallets()
            moneyOwedNames = try await getMoneyOwed().namesByID
            balance = balances.first { $0.wallet.id == walletID }
            walletsByID = Dictionary(wallets.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            sections = groupByDay(transactions.map { Row(transaction: $0, category: $0.categoryID.flatMap { categoriesByID[$0] }) })
        } catch {
            Self.logger.error("Wallet failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Hides or shows amounts on Summary, Assets & Debts and Wallets, and remembers the choice.
    func toggleAmountVisibility() {
        settingsStore.update { $0.hidesAmounts.toggle() }
    }

    /// Prefills the adjust field with the current balance, or leaves it empty when the balance is negative.
    func startAdjusting() {
        guard let current = balance?.balance, current >= 0 else {
            adjustText = ""
            return
        }
        adjustText = AmountInput.text(for: current, language: language)
    }

    /// Records the difference between the typed balance and the current one, then reloads.
    /// - Throws: `DomainError.invalidAmount` when the typed balance is not valid.
    func adjust() async throws {
        guard canAdjust, let adjustedBalance else {
            throw DomainError.invalidAmount
        }
        _ = try await adjustWalletBalance(walletID: walletID, actualBalance: adjustedBalance)
        await load()
    }

    /// Renames the wallet, then reloads.
    /// - Throws: `DomainError.duplicateWalletName` when another wallet has the name; `.invalidAmount` when it is blank.
    func rename(to name: String) async throws {
        try await renameWallet(id: walletID, name: name)
        await load()
    }

    /// Updates the notification source app names linked to the wallet, then reloads.
    /// - Parameter names: The full list of source app names to store on the wallet.
    /// - Throws: `DomainError.sourceAppInUse` when another wallet already uses one of the apps;
    ///   `DomainError.notFound` when the wallet does not exist.
    func updateSourceApps(_ names: [String]) async throws {
        _ = try await updateWalletSourceApps(walletID: walletID, appNames: names)
        await load()
    }

    /// Deletes the wallet.
    /// - Throws: `DomainError.walletInUse` when a transaction uses it.
    func delete() async throws {
        try await deleteWallet(id: walletID)
        balance = nil
    }

    /// Reloads after every store save until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in changes.changes() {
            await load()
        }
    }

    // MARK: - Helpers

    /// Groups newest-first rows by calendar day, keeping their order.
    private func groupByDay(_ rows: [Row]) -> [(day: Date, rows: [Row])] {
        var sections: [(day: Date, rows: [Row])] = []
        for row in rows {
            let day = calendar.startOfDay(for: row.transaction.date)
            if let last = sections.last, last.day == day {
                sections[sections.count - 1].rows.append(row)
            } else {
                sections.append((day, [row]))
            }
        }
        return sections
    }
}

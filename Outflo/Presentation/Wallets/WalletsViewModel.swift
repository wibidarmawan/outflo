//
//  WalletsViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for the Wallets tab: every wallet with its balance, and their total.
@Observable
@MainActor
final class WalletsViewModel {
    // MARK: - State

    /// Every wallet with its current balance, banks first.
    private(set) var balances: [WalletBalance] = []
    /// False until the first load finishes, so the empty state does not flash.
    private(set) var hasLoaded = false

    @ObservationIgnored private let getWalletBalances: GetWalletBalances
    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let changes: StoreChangeSignal
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "WalletsViewModel")

    // MARK: - Init

    /// Creates the view model.
    init(getWalletBalances: GetWalletBalances, settingsStore: AppSettingsStore, changes: StoreChangeSignal) {
        self.getWalletBalances = getWalletBalances
        self.settingsStore = settingsStore
        self.changes = changes
    }

    // MARK: - Derived

    /// The sum of every wallet's balance.
    var total: Decimal {
        balances.reduce(0) { $0 + $1.balance }
    }

    /// True while the owner hides amounts on Summary, Assets & Debts and Wallets.
    var hidesAmounts: Bool {
        settingsStore.settings.hidesAmounts
    }

    // MARK: - Actions

    /// Loads every wallet's balance.
    func load() async {
        do {
            balances = try await getWalletBalances()
            hasLoaded = true
        } catch {
            Self.logger.error("Wallets failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Hides or shows amounts on Summary, Assets & Debts and Wallets, and remembers the choice.
    func toggleAmountVisibility() {
        settingsStore.update { $0.hidesAmounts.toggle() }
    }

    /// Reloads after every store save until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in changes.changes() {
            await load()
        }
    }
}

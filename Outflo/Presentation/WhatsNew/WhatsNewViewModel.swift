//
//  WhatsNewViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import Foundation
import Observation

/// The one-time wallet step for existing users: enter the BCA balance, then move existing data onto a BCA wallet.
@Observable
@MainActor
final class WhatsNewViewModel {
    // MARK: - State

    /// The current BCA balance as typed.
    var balanceText = ""
    /// True while `finish()` runs.
    private(set) var isFinishing = false

    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let migrateToWallets: MigrateToWallets
    @ObservationIgnored private let storeFailed: Bool

    // MARK: - Init

    /// Creates the view model.
    /// - Parameters:
    ///   - language: decides the balance's separators.
    ///   - storeFailed: true when only the in-memory fallback store is open; the step then waits for a later launch.
    init(language: AppLanguage, settingsStore: AppSettingsStore, migrateToWallets: MigrateToWallets, storeFailed: Bool = false) {
        self.language = language
        self.settingsStore = settingsStore
        self.migrateToWallets = migrateToWallets
        self.storeFailed = storeFailed
    }

    // MARK: - Derived

    /// True for an existing user who has not done the wallet step yet, while the real store is open.
    var isNeeded: Bool {
        !storeFailed && settingsStore.settings.hasCompletedOnboarding && !settingsStore.settings.hasCompletedWalletSetup
    }

    /// True when a balance of 0 or more is typed.
    var canContinue: Bool {
        guard let balance else {
            return false
        }
        return balance >= 0
    }

    private var balance: Decimal? {
        AmountInput.parse(balanceText, language: language)
    }

    // MARK: - Actions

    /// Moves existing data onto the BCA wallet, then marks the step done; a failed move leaves it pending.
    /// Does nothing while a previous call still runs.
    /// - Throws: `StoreUnavailableError` while only the in-memory store is open, `DomainError.invalidAmount`
    ///   when the balance is not valid, or the migration's error.
    func finish() async throws {
        guard !isFinishing else {
            return
        }
        guard !storeFailed else {
            throw StoreUnavailableError()
        }
        guard canContinue, let balance else {
            throw DomainError.invalidAmount
        }
        isFinishing = true
        defer { isFinishing = false }
        _ = try await migrateToWallets(currentBalance: balance)
        settingsStore.update { $0.hasCompletedWalletSetup = true }
    }
}

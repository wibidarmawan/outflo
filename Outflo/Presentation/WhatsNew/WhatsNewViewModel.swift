//
//  WhatsNewViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import Foundation
import Observation

/// The one-time update flow for existing users: wallet migration, then category preset selection.
@Observable
@MainActor
final class WhatsNewViewModel {
    // MARK: - Types

    /// Which step of the update flow is currently active.
    enum Step: Equatable {
        case wallet
        case categories
    }

    // MARK: - State

    /// The current BCA balance as typed.
    var balanceText = ""
    /// The selected category presets for the categories step.
    var selection = CategoryPresetSelection()
    /// True while a step's finish action runs.
    private(set) var isFinishing = false

    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let migrateToWallets: MigrateToWallets
    @ObservationIgnored private let applyCategoryPresets: ApplyCategoryPresets
    @ObservationIgnored private let storeFailed: Bool

    // MARK: - Init

    /// Creates the view model.
    /// - Parameters:
    ///   - language: decides the balance's separators.
    ///   - storeFailed: true when only the in-memory fallback store is open; the flow then waits for a later launch.
    init(
        language: AppLanguage,
        settingsStore: AppSettingsStore,
        migrateToWallets: MigrateToWallets,
        applyCategoryPresets: ApplyCategoryPresets,
        storeFailed: Bool = false
    ) {
        self.language = language
        self.settingsStore = settingsStore
        self.migrateToWallets = migrateToWallets
        self.applyCategoryPresets = applyCategoryPresets
        self.storeFailed = storeFailed
    }

    // MARK: - Derived

    /// The next incomplete step, or nil once both wallet and category setup are done.
    var step: Step? {
        if !settingsStore.settings.hasCompletedWalletSetup {
            return .wallet
        }
        if !settingsStore.settings.hasCompletedCategorySetup {
            return .categories
        }
        return nil
    }

    /// True for an existing user who still has an incomplete What's New step while the real store is open.
    var isNeeded: Bool {
        !storeFailed && settingsStore.settings.hasCompletedOnboarding && step != nil
    }

    /// True when a balance of 0 or more is typed for the wallet step.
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

    /// Moves existing data onto the BCA wallet, then marks the wallet step done; a failed move leaves it pending.
    /// Does nothing while a previous call still runs.
    /// - Throws: `StoreUnavailableError` while only the in-memory store is open, `DomainError.invalidAmount`
    ///   when the balance is not valid, or the migration's error.
    func finishWallet() async throws {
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

    /// Applies the chosen category presets and migrates legacy myBCA categories, then marks the category step done.
    /// Does nothing while a previous call still runs.
    /// - Throws: `StoreUnavailableError` while only the in-memory store is open, or the apply error.
    func finishCategories() async throws {
        guard !isFinishing else {
            return
        }
        guard !storeFailed else {
            throw StoreUnavailableError()
        }
        isFinishing = true
        defer { isFinishing = false }
        try await applyCategoryPresets(selection.presets)
        settingsStore.update { $0.hasCompletedCategorySetup = true }
    }
}

//
//  OnboardingViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Observation
import os

/// The first-run walkthrough: how it works, wallets, categories, automation, then badge permission (spec 6.6).
@Observable
@MainActor
final class OnboardingViewModel {
    /// The walkthrough's pages, in order.
    enum Page: Int, CaseIterable {
        case howItWorks, addWallets, chooseCategories, setUpAutomation, badgePermission
    }

    // MARK: - State

    /// The page on screen.
    var page: Page = .howItWorks
    /// Wallets added on the wallets page.
    private(set) var wallets: [Wallet] = []
    /// Category presets chosen on the categories page.
    var selection = CategoryPresetSelection()
    /// True while finishing applies presets and stores settings.
    private(set) var isFinishing = false

    /// True once the owner finished or skipped the walkthrough.
    var isFinished: Bool {
        settingsStore.settings.hasCompletedOnboarding
    }

    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let getWallets: GetWallets
    @ObservationIgnored private let applyCategoryPresets: ApplyCategoryPresets
    @ObservationIgnored private let requestBadgeAuthorization: @MainActor () async -> Void
    @ObservationIgnored private let storeFailed: Bool
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "OnboardingViewModel")

    // MARK: - Init

    /// Creates the view model.
    /// - Parameters:
    ///   - requestBadgeAuthorization: shows the system badge permission prompt.
    ///   - storeFailed: true when only the in-memory fallback store is open; the category step then waits for What's New.
    init(
        settingsStore: AppSettingsStore,
        getWallets: GetWallets,
        applyCategoryPresets: ApplyCategoryPresets,
        requestBadgeAuthorization: @escaping @MainActor () async -> Void,
        storeFailed: Bool = false
    ) {
        self.settingsStore = settingsStore
        self.getWallets = getWallets
        self.applyCategoryPresets = applyCategoryPresets
        self.requestBadgeAuthorization = requestBadgeAuthorization
        self.storeFailed = storeFailed
    }

    // MARK: - Actions

    /// Reloads the wallets added so far; a failure logs and keeps the current list.
    func loadWallets() async {
        do {
            wallets = try await getWallets()
        } catch {
            Self.logger.error("Wallets failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Moves to the next page, or finishes after the last one.
    func next() async throws {
        guard let nextPage = Page(rawValue: page.rawValue + 1) else {
            try await finish()
            return
        }
        page = nextPage
    }

    /// Ends the walkthrough from any page, applying the current preset selection (defaults if unchanged).
    func skip() async throws {
        try await finish()
    }

    /// Asks for badge permission, then finishes.
    func requestBadgePermission() async throws {
        await requestBadgeAuthorization()
        try await finish()
    }

    /// Applies the chosen presets, then marks onboarding and both What's New steps done in one save.
    /// On the in-memory fallback store the presets are not applied, so What's New offers the category step later.
    private func finish() async throws {
        guard !isFinishing else {
            return
        }
        isFinishing = true
        defer { isFinishing = false }
        if !storeFailed {
            try await applyCategoryPresets(selection.presets)
        }
        let appliedPresets = !storeFailed
        settingsStore.update { settings in
            settings.hasCompletedOnboarding = true
            settings.hasCompletedWalletSetup = true
            settings.hasCompletedCategorySetup = appliedPresets
        }
    }
}

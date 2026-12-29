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
    enum Page: CaseIterable {
        case howItWorks, addWallets, chooseCategories, setUpAutomation, badgePermission

        /// What is left once a restore brought back the wallets and categories.
        static let afterRestore: [Page] = [.setUpAutomation, .badgePermission]
    }

    // MARK: - State

    /// The pages the owner can go through, in order.
    /// Stored, not read from the settings: finishing changes those while the last page is still on screen.
    private(set) var pages: [Page]
    /// The page on screen.
    var page: Page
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
    @ObservationIgnored private let settleInterruptedRestore: @MainActor () async -> Bool
    @ObservationIgnored private let requestBadgeAuthorization: @MainActor () async -> Void
    @ObservationIgnored private let storeFailed: Bool
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "OnboardingViewModel")

    // MARK: - Init

    /// Creates the view model.
    /// - Parameters:
    ///   - settleInterruptedRestore: settles a restore the app died in; returns whether none is left to settle.
    ///   - requestBadgeAuthorization: shows the system badge permission prompt.
    ///   - storeFailed: true when only the in-memory fallback store is open; the category step then waits for What's New.
    init(
        settingsStore: AppSettingsStore,
        getWallets: GetWallets,
        applyCategoryPresets: ApplyCategoryPresets,
        settleInterruptedRestore: @escaping @MainActor () async -> Bool,
        requestBadgeAuthorization: @escaping @MainActor () async -> Void,
        storeFailed: Bool = false
    ) {
        self.settingsStore = settingsStore
        self.getWallets = getWallets
        self.applyCategoryPresets = applyCategoryPresets
        self.settleInterruptedRestore = settleInterruptedRestore
        self.requestBadgeAuthorization = requestBadgeAuthorization
        self.storeFailed = storeFailed
        let isRestored = settingsStore.settings.hasCompletedCategorySetup
        pages = isRestored ? Page.afterRestore : Page.allCases
        page = isRestored ? .setUpAutomation : .howItWorks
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

    /// Moves to the next page, or finishes after the last one; a page that is no longer offered leads to the first.
    func next() async throws {
        guard page != pages.last, let nextPage = pages.page(1, from: page) ?? pages.first else {
            try await finish()
            return
        }
        page = nextPage
    }

    /// Leaves out the wallet and category steps, which a restore has done, and moves on when the page on screen was one of them.
    func continueAfterRestore() {
        pages = Page.afterRestore
        guard !pages.contains(page) else {
            return
        }
        page = .setUpAutomation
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
    /// An interrupted restore is settled first, because nothing may be added to restored categories; if that fails, What's New
    /// offers the step later too.
    private func finish() async throws {
        guard !isFinishing else {
            return
        }
        isFinishing = true
        defer { isFinishing = false }
        let isSettled = await settleInterruptedRestore()
        settingsStore.reload()
        let appliesPresets = isSettled && !storeFailed && !settingsStore.settings.hasCompletedCategorySetup
        if appliesPresets {
            try await applyCategoryPresets(selection.presets)
        }
        settingsStore.update { settings in
            settings.hasCompletedOnboarding = true
            settings.hasCompletedWalletSetup = true
            if appliesPresets {
                settings.hasCompletedCategorySetup = true
            }
        }
    }
}

// MARK: - Page order

extension [OnboardingViewModel.Page] {
    /// The page `offset` places after `page`, or nil past the first or the last one.
    func page(_ offset: Int, from page: Element) -> Element? {
        guard let index = firstIndex(of: page), indices.contains(index + offset) else {
            return nil
        }
        return self[index + offset]
    }
}

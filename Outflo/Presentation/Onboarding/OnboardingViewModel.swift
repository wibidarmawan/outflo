//
//  OnboardingViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Observation

/// The first-run walkthrough: how it works, the automation, then badge permission (spec 7.6f).
@Observable
@MainActor
final class OnboardingViewModel {
    /// The walkthrough's pages, in order.
    enum Page: Int, CaseIterable {
        case howItWorks, setUpAutomation, badgePermission
    }

    // MARK: - State

    /// The page on screen.
    var page: Page = .howItWorks

    /// True once the owner finished or skipped the walkthrough.
    var isFinished: Bool {
        settingsStore.settings.hasCompletedOnboarding
    }

    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let requestBadgeAuthorization: @MainActor () async -> Void

    // MARK: - Init

    /// Creates the view model.
    /// - Parameter requestBadgeAuthorization: shows the system badge permission prompt.
    init(settingsStore: AppSettingsStore, requestBadgeAuthorization: @escaping @MainActor () async -> Void) {
        self.settingsStore = settingsStore
        self.requestBadgeAuthorization = requestBadgeAuthorization
    }

    // MARK: - Actions

    /// Moves to the next page, or finishes after the last one.
    func next() {
        guard let nextPage = Page(rawValue: page.rawValue + 1) else {
            finish()
            return
        }
        page = nextPage
    }

    /// Ends the walkthrough from any page.
    func skip() {
        finish()
    }

    /// Asks for badge permission, then finishes.
    func requestBadgePermission() async {
        await requestBadgeAuthorization()
        finish()
    }

    /// A new user has no data to move, so the What's New wallet step is done too.
    private func finish() {
        settingsStore.update { settings in
            settings.hasCompletedOnboarding = true
            settings.hasCompletedWalletSetup = true
        }
    }
}

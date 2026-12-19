//
//  OnboardingViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct OnboardingViewModelTests {
    private let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
    }

    private func makeStore() -> AppSettingsStore {
        let repository = UserDefaultsSettingsRepository(defaults: defaults)
        return AppSettingsStore(load: LoadSettings(settings: repository), save: SaveSettings(settings: repository))
    }

    private func makeViewModel() -> OnboardingViewModel {
        OnboardingViewModel(settingsStore: makeStore(), requestBadgeAuthorization: {})
    }

    @Test func startsAtHowItWorks() {
        let viewModel = makeViewModel()

        #expect(viewModel.page == .howItWorks)
        #expect(viewModel.isFinished == false)
    }

    @Test func skipCompletesOnboarding() {
        let viewModel = makeViewModel()

        viewModel.skip()

        #expect(viewModel.isFinished)
        #expect(makeStore().settings.hasCompletedOnboarding)
    }

    @Test func nextAfterLastPageCompletes() {
        let viewModel = makeViewModel()

        viewModel.next()
        #expect(viewModel.page == .setUpAutomation)
        viewModel.next()
        #expect(viewModel.page == .badgePermission)
        #expect(viewModel.isFinished == false)
        viewModel.next()

        #expect(viewModel.isFinished)
    }

    @Test func onboardingFinishSkipsWhatsNew() async {
        let viewModel = makeViewModel()
        #expect(makeStore().settings.hasCompletedWalletSetup == false)

        await viewModel.requestBadgePermission()

        #expect(viewModel.isFinished)
        #expect(makeStore().settings.hasCompletedWalletSetup)
    }
}

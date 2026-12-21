//
//  OnboardingViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import SwiftData
import Testing
@testable import Outflo

@MainActor
@Suite struct OnboardingViewModelTests {
    private let store: ModelContainer
    private let defaults: UserDefaults
    private let container: AppContainer

    init() throws {
        store = try OutfloStore.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(store: store, defaults: defaults)
    }

    private func makeStore() -> AppSettingsStore {
        container.makeSettingsStore()
    }

    private func makeViewModel(
        settingsStore: AppSettingsStore? = nil,
        applyCategoryPresets: ApplyCategoryPresets? = nil,
        storeFailed: Bool = false
    ) -> OnboardingViewModel {
        OnboardingViewModel(
            settingsStore: settingsStore ?? makeStore(),
            getWallets: container.getWallets,
            applyCategoryPresets: applyCategoryPresets ?? container.applyCategoryPresets,
            requestBadgeAuthorization: {},
            storeFailed: storeFailed
        )
    }

    @Test func startsAtHowItWorks() {
        let viewModel = makeViewModel()

        #expect(viewModel.page == .howItWorks)
        #expect(viewModel.isFinished == false)
    }

    @Test func skipAppliesDefaultCategories() async throws {
        let settingsStore = makeStore()
        let viewModel = makeViewModel(settingsStore: settingsStore)

        try await viewModel.skip()

        let stored = try await container.getCategories()
        #expect(stored.count == 8)
        #expect(viewModel.isFinished)
        #expect(makeStore().settings.hasCompletedOnboarding)
        #expect(makeStore().settings.hasCompletedWalletSetup)
        #expect(makeStore().settings.hasCompletedCategorySetup)
    }

    @Test func finishAppliesChosenCategories() async throws {
        let viewModel = makeViewModel()
        let groceries = try #require(CategoryPresets.all.first { $0.kind == .expense && $0.key == "groceries" })
        let shopping = try #require(CategoryPresets.all.first { $0.kind == .expense && $0.key == "shopping" })
        viewModel.selection.toggle(groceries)
        viewModel.selection.toggle(shopping)

        for _ in OnboardingViewModel.Page.allCases {
            try await viewModel.next()
        }

        let expenseKeys = Set(
            try await container.getCategories()
                .filter { $0.kind == .expense }
                .compactMap(\.presetKey)
        )
        #expect(expenseKeys == ["food", "transport", "bills", "shopping", "other"])
        #expect(viewModel.isFinished)
    }

    @Test func fallbackStoreLeavesCategoryStepForWhatsNew() async throws {
        let viewModel = makeViewModel(storeFailed: true)

        try await viewModel.skip()

        #expect(try await container.getCategories().isEmpty)
        #expect(viewModel.isFinished)
        #expect(makeStore().settings.hasCompletedOnboarding)
        #expect(makeStore().settings.hasCompletedWalletSetup)
        #expect(makeStore().settings.hasCompletedCategorySetup == false)
    }

    @Test func failedApplyKeepsOnboardingOpen() async {
        let failingApply = ApplyCategoryPresets(
            categories: FailingCategoryRepository(),
            transactions: SwiftDataTransactionRepository(modelContainer: store)
        )
        let settingsStore = makeStore()
        let viewModel = makeViewModel(settingsStore: settingsStore, applyCategoryPresets: failingApply)

        await #expect(throws: FailingCategoryRepository.Failure.self) {
            try await viewModel.skip()
        }

        #expect(viewModel.isFinished == false)
        #expect(makeStore().settings.hasCompletedOnboarding == false)
        #expect(makeStore().settings.hasCompletedWalletSetup == false)
        #expect(makeStore().settings.hasCompletedCategorySetup == false)
    }

    @Test func walletsPageListsAddedWallets() async throws {
        let gopayPreset = try #require(WalletPresets.preset(key: "gopay"))
        let gopay = try await container.addWallet(preset: gopayPreset, name: "", balance: 150_000)
        let viewModel = makeViewModel()

        await viewModel.loadWallets()

        #expect(viewModel.wallets == [gopay])
    }

    @Test func nextAfterLastPageCompletes() async throws {
        let viewModel = makeViewModel()

        try await viewModel.next()
        #expect(viewModel.page == .addWallets)
        try await viewModel.next()
        #expect(viewModel.page == .chooseCategories)
        try await viewModel.next()
        #expect(viewModel.page == .setUpAutomation)
        try await viewModel.next()
        #expect(viewModel.page == .badgePermission)
        #expect(viewModel.isFinished == false)
        try await viewModel.next()

        #expect(viewModel.isFinished)
    }

    @Test func onboardingFinishSkipsWhatsNew() async throws {
        let viewModel = makeViewModel()
        #expect(makeStore().settings.hasCompletedWalletSetup == false)
        #expect(makeStore().settings.hasCompletedCategorySetup == false)

        try await viewModel.requestBadgePermission()

        #expect(viewModel.isFinished)
        #expect(makeStore().settings.hasCompletedOnboarding)
        #expect(makeStore().settings.hasCompletedWalletSetup)
        #expect(makeStore().settings.hasCompletedCategorySetup)
    }
}

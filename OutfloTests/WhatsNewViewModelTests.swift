//
//  WhatsNewViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Data
import Domain
import Foundation
import SwiftData
import Testing
@testable import Outflo

@MainActor
@Suite struct WhatsNewViewModelTests {
    // MARK: - Fixtures

    private let store: ModelContainer
    private let defaults: UserDefaults
    private let container: AppContainer
    private let now: Date

    init() throws {
        let fixedNow = Date(timeIntervalSince1970: 1_797_000_000)
        now = fixedNow
        store = try OutfloStore.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(
            store: store,
            defaults: defaults,
            calendar: Calendar(identifier: .gregorian),
            now: { fixedNow }
        )
    }

    private func makeViewModel(
        settingsStore: AppSettingsStore? = nil,
        migrateToWallets: MigrateToWallets? = nil,
        applyCategoryPresets: ApplyCategoryPresets? = nil
    ) -> WhatsNewViewModel {
        WhatsNewViewModel(
            language: .english,
            settingsStore: settingsStore ?? container.makeSettingsStore(),
            migrateToWallets: migrateToWallets ?? container.migrateToWallets,
            applyCategoryPresets: applyCategoryPresets ?? container.applyCategoryPresets
        )
    }

    /// A migration whose wallet store fails, as when the store can't be written.
    private func makeFailingMigration() -> MigrateToWallets {
        let fixedNow = now
        return MigrateToWallets(
            wallets: FailingWalletRepository(),
            transactions: SwiftDataTransactionRepository(modelContainer: store),
            now: { fixedNow }
        )
    }

    /// A preset applier whose category store fails, as when the store can't be written.
    private func makeFailingApply() -> ApplyCategoryPresets {
        ApplyCategoryPresets(
            categories: FailingCategoryRepository(),
            transactions: SwiftDataTransactionRepository(modelContainer: store)
        )
    }

    private func completeOnboarding(in settingsStore: AppSettingsStore) {
        settingsStore.update { $0.hasCompletedOnboarding = true }
    }

    // MARK: - Tests

    @Test func whatsNewShowsOnlyForExistingUsers() {
        let settingsStore = container.makeSettingsStore()
        let viewModel = makeViewModel(settingsStore: settingsStore)

        #expect(!viewModel.isNeeded)
        completeOnboarding(in: settingsStore)
        #expect(viewModel.isNeeded)
        settingsStore.update {
            $0.hasCompletedWalletSetup = true
            $0.hasCompletedCategorySetup = true
        }
        #expect(!viewModel.isNeeded)
    }

    @Test func ownerAfterWalletUpdateSeesOnlyCategories() {
        let settingsStore = container.makeSettingsStore()
        settingsStore.update {
            $0.hasCompletedOnboarding = true
            $0.hasCompletedWalletSetup = true
        }
        let viewModel = makeViewModel(settingsStore: settingsStore)

        #expect(viewModel.step == .categories)
        #expect(viewModel.isNeeded)
    }

    @Test func olderDataSeesWalletThenCategories() async throws {
        let settingsStore = container.makeSettingsStore()
        completeOnboarding(in: settingsStore)
        let viewModel = makeViewModel(settingsStore: settingsStore)
        viewModel.balanceText = "1,000,000"

        #expect(viewModel.step == .wallet)
        try await viewModel.finishWallet()
        #expect(viewModel.step == .categories)
        #expect(viewModel.isNeeded)
    }

    @Test func continueNeedsABalanceOfZeroOrMore() {
        let viewModel = makeViewModel()

        #expect(!viewModel.canContinue)
        viewModel.balanceText = "-5"
        #expect(!viewModel.canContinue)
        viewModel.balanceText = "1,5"
        #expect(!viewModel.canContinue)
        viewModel.balanceText = "0"
        #expect(viewModel.canContinue)
        viewModel.balanceText = "2,500,000"
        #expect(viewModel.canContinue)
    }

    @Test func finishCreatesBCAWalletThenSetsFlag() async throws {
        let notification = IncomingNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 31,000.00 at Food & Beverage.",
            date: now
        )
        _ = try await container.logTransactionFromNotification(notification)
        let settingsStore = container.makeSettingsStore()
        completeOnboarding(in: settingsStore)
        let viewModel = makeViewModel(settingsStore: settingsStore)
        viewModel.balanceText = "2,500,000"

        try await viewModel.finishWallet()

        let wallets = try await container.getWallets()
        let bca = try #require(wallets.first)
        #expect(wallets.count == 1)
        #expect(bca.sourceAppNames.contains(IntakeRules.bcaAppName))
        #expect(bca.openingBalance == 2_500_000)
        let transactions = try await container.getTransactions(monthContaining: now)
        #expect(transactions.map(\.walletID) == [bca.id])
        #expect(settingsStore.settings.hasCompletedWalletSetup)
        #expect(container.makeSettingsStore().settings.hasCompletedWalletSetup)
        #expect(viewModel.step == .categories)
        #expect(!viewModel.isFinishing)
    }

    @Test func finishCategoriesAppliesSelectionThenSetsFlag() async throws {
        let settingsStore = container.makeSettingsStore()
        settingsStore.update {
            $0.hasCompletedOnboarding = true
            $0.hasCompletedWalletSetup = true
        }
        let viewModel = makeViewModel(settingsStore: settingsStore)
        let shopping = try #require(CategoryPresets.all.first { $0.kind == .expense && $0.key == "shopping" })
        viewModel.selection.toggle(shopping)

        try await viewModel.finishCategories()

        let expenseKeys = Set(
            try await container.getCategories()
                .filter { $0.kind == .expense }
                .compactMap(\.presetKey)
        )
        #expect(expenseKeys == ["food", "groceries", "transport", "bills", "shopping", "other"])
        #expect(settingsStore.settings.hasCompletedCategorySetup)
        #expect(container.makeSettingsStore().settings.hasCompletedCategorySetup)
        #expect(!viewModel.isNeeded)
        #expect(!viewModel.isFinishing)
    }

    @Test func failedMigrationKeepsStepPending() async {
        let settingsStore = container.makeSettingsStore()
        completeOnboarding(in: settingsStore)
        let viewModel = makeViewModel(settingsStore: settingsStore, migrateToWallets: makeFailingMigration())
        viewModel.balanceText = "100,000"

        await #expect(throws: FailingWalletRepository.ReadFailure.self) {
            try await viewModel.finishWallet()
        }

        #expect(!settingsStore.settings.hasCompletedWalletSetup)
        #expect(!container.makeSettingsStore().settings.hasCompletedWalletSetup)
        #expect(viewModel.isNeeded)
        #expect(!viewModel.isFinishing)
        #expect(viewModel.canContinue)
    }

    @Test func failedApplyKeepsCategoryStepPending() async {
        let settingsStore = container.makeSettingsStore()
        settingsStore.update {
            $0.hasCompletedOnboarding = true
            $0.hasCompletedWalletSetup = true
        }
        let viewModel = makeViewModel(settingsStore: settingsStore, applyCategoryPresets: makeFailingApply())

        await #expect(throws: FailingCategoryRepository.Failure.self) {
            try await viewModel.finishCategories()
        }

        #expect(!settingsStore.settings.hasCompletedCategorySetup)
        #expect(!container.makeSettingsStore().settings.hasCompletedCategorySetup)
        #expect(viewModel.isNeeded)
        #expect(!viewModel.isFinishing)
    }

    @Test func failedStoreHoldsTheStepForALaterLaunch() async throws {
        let fixedNow = now
        let failedContainer = AppContainer(store: store, defaults: defaults, storeFailed: true, now: { fixedNow })
        let settingsStore = failedContainer.makeSettingsStore()
        completeOnboarding(in: settingsStore)
        let viewModel = failedContainer.makeWhatsNewViewModel(settingsStore: settingsStore, language: .english)
        viewModel.balanceText = "2,500,000"

        #expect(!viewModel.isNeeded)
        await #expect(throws: StoreUnavailableError.self) {
            try await viewModel.finishWallet()
        }
        await #expect(throws: StoreUnavailableError.self) {
            try await viewModel.finishCategories()
        }

        #expect(!settingsStore.settings.hasCompletedWalletSetup)
        #expect(!settingsStore.settings.hasCompletedCategorySetup)
        #expect(try await failedContainer.getWallets().isEmpty)
        #expect(makeViewModel(settingsStore: container.makeSettingsStore()).isNeeded)
    }

    @Test func finishRejectsAnInvalidBalance() async {
        let settingsStore = container.makeSettingsStore()
        completeOnboarding(in: settingsStore)
        let viewModel = makeViewModel(settingsStore: settingsStore)
        viewModel.balanceText = "abc"

        await #expect(throws: DomainError.invalidAmount) {
            try await viewModel.finishWallet()
        }

        #expect(!settingsStore.settings.hasCompletedWalletSetup)
    }
}

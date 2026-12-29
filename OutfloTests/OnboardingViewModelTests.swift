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
    /// What the restored file holds: one category of the owner's, and none of the presets.
    private static let fileBackup = Backup(
        records: OutfloRecords(categories: [
            Domain.Category(name: "Pets", origin: .user, colorKey: .pink, symbolName: "pawprint", kind: .expense),
        ]),
        dismissedTransferPairs: [],
        exportedAt: Date(timeIntervalSince1970: 1_798_137_000),
        appVersion: "0.9"
    )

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
        settleInterruptedRestore: @escaping @MainActor () async -> Bool = { true },
        storeFailed: Bool = false
    ) -> OnboardingViewModel {
        OnboardingViewModel(
            settingsStore: settingsStore ?? makeStore(),
            getWallets: container.getWallets,
            applyCategoryPresets: applyCategoryPresets ?? container.applyCategoryPresets,
            settleInterruptedRestore: settleInterruptedRestore,
            requestBadgeAuthorization: {},
            storeFailed: storeFailed
        )
    }

    /// A folder of its own for one test's safety copies; the test removes it.
    private func makeSafetyCopyDirectory() -> URL {
        URL.temporaryDirectory.appending(path: "OnboardingViewModelTests-\(UUID().uuidString)")
    }

    /// Restores `fileBackup` on the empty phone, then reads the settings again like the app does.
    private func restoreData(reloading settingsStore: AppSettingsStore) async throws {
        let directory = makeSafetyCopyDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let restoringContainer = AppContainer(store: store, defaults: defaults, safetyCopyDirectory: directory)
        let preview = try await restoringContainer.previewRestore(.checked(Self.fileBackup))
        #expect(try await restoringContainer.restoreBackup(preview) == .restored)
        settingsStore.reload()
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

    // MARK: - After a restore

    @Test func restoreLeavesTwoPages() async throws {
        let settingsStore = makeStore()
        let viewModel = makeViewModel(settingsStore: settingsStore)
        #expect(viewModel.pages == OnboardingViewModel.Page.allCases)

        try await restoreData(reloading: settingsStore)
        viewModel.continueAfterRestore()

        #expect(viewModel.pages == [.setUpAutomation, .badgePermission])
        #expect(viewModel.page == .setUpAutomation)
        #expect(viewModel.isFinished == false)
    }

    /// A crash after the data was replaced is settled when the walkthrough is already on screen.
    @Test func restoreSettledAfterLaunchMovesOnFromASkippedPage() async throws {
        let settingsStore = makeStore()
        let viewModel = makeViewModel(settingsStore: settingsStore)
        try await viewModel.next()
        try await viewModel.next()
        try await restoreData(reloading: settingsStore)
        // Only `continueAfterRestore()` changes the pages, never the settings by themselves.
        #expect(viewModel.pages == OnboardingViewModel.Page.allCases)
        #expect(viewModel.page == .chooseCategories)

        viewModel.continueAfterRestore()

        #expect(viewModel.pages == [.setUpAutomation, .badgePermission])
        #expect(viewModel.page == .setUpAutomation)
    }

    @Test func continuingAgainStaysOnTheLastPage() async throws {
        let settingsStore = makeStore()
        let viewModel = makeViewModel(settingsStore: settingsStore)
        try await restoreData(reloading: settingsStore)
        viewModel.continueAfterRestore()
        try await viewModel.next()

        viewModel.continueAfterRestore()

        #expect(viewModel.page == .badgePermission)
    }

    @Test func reopeningAfterRestoreStartsAtAutomation() async throws {
        try await restoreData(reloading: makeStore())

        let viewModel = makeViewModel()

        #expect(viewModel.pages == [.setUpAutomation, .badgePermission])
        #expect(viewModel.page == .setUpAutomation)
        #expect(viewModel.isFinished == false)
    }

    @Test func finishAfterRestoreAddsNoCategories() async throws {
        let settingsStore = makeStore()
        let viewModel = makeViewModel(settingsStore: settingsStore)
        try await restoreData(reloading: settingsStore)
        viewModel.continueAfterRestore()

        try await viewModel.next()
        try await viewModel.next()

        #expect(viewModel.isFinished)
        #expect(try await container.getCategories() == Self.fileBackup.records.categories)
    }

    @Test func skipAfterRestoreAddsNoCategories() async throws {
        let settingsStore = makeStore()
        let viewModel = makeViewModel(settingsStore: settingsStore)
        try await restoreData(reloading: settingsStore)
        viewModel.continueAfterRestore()

        try await viewModel.skip()

        #expect(viewModel.isFinished)
        #expect(try await container.getCategories() == Self.fileBackup.records.categories)
    }

    @Test(arguments: [false, true])
    func restoredSetupStaysDone(storeFailed: Bool) async throws {
        try await restoreData(reloading: makeStore())
        let viewModel = makeViewModel(storeFailed: storeFailed)

        try await viewModel.skip()

        #expect(makeStore().settings.hasCompletedOnboarding)
        #expect(makeStore().settings.hasCompletedWalletSetup)
        #expect(makeStore().settings.hasCompletedCategorySetup)
        #expect(try await container.getCategories() == Self.fileBackup.records.categories)
    }

    /// The app died after the data was replaced; the owner skips before the launch has settled it.
    @Test func skipBeforeACrashIsSettledAddsNoCategories() async throws {
        let directory = makeSafetyCopyDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let emptyPhone = Backup(
            records: OutfloRecords(), dismissedTransferPairs: [], exportedAt: Self.fileBackup.exportedAt, appVersion: "1.0"
        )
        let safetyCopies = FileSafetyCopyStore(directory: directory)
        try safetyCopies.stage(JSONBackupCoder().encode(emptyPhone))
        try await SwiftDataRecordsRepository(modelContainer: store).replaceAll(with: Self.fileBackup.records)
        let crashedContainer = AppContainer(store: store, defaults: defaults, safetyCopyDirectory: directory)
        let viewModel = makeViewModel(settleInterruptedRestore: crashedContainer.settleInterruptedRestore)

        try await viewModel.skip()

        #expect(viewModel.isFinished)
        #expect(try await container.getCategories() == Self.fileBackup.records.categories)
        #expect(makeStore().settings.hasCompletedWalletSetup)
        #expect(makeStore().settings.hasCompletedCategorySetup)
        #expect(try safetyCopies.staged() == nil)
    }

    /// Whether the data was restored is unknown then, so the category step is left for What's New.
    @Test func skipWhileSettlingFailsLeavesTheCategoryStep() async throws {
        let directory = makeSafetyCopyDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        // A copy from a newer Outflo can't be settled.
        try FileSafetyCopyStore(directory: directory).stage(Data(#"{"app": "Outflo", "formatVersion": 3}"#.utf8))
        let crashedContainer = AppContainer(store: store, defaults: defaults, safetyCopyDirectory: directory)
        let viewModel = makeViewModel(settleInterruptedRestore: crashedContainer.settleInterruptedRestore)

        try await viewModel.skip()

        #expect(viewModel.isFinished)
        #expect(try await container.getCategories().isEmpty)
        #expect(makeStore().settings.hasCompletedOnboarding)
        #expect(makeStore().settings.hasCompletedCategorySetup == false)
    }

    @Test func nextFromAPageThatIsGoneGoesToTheFirstOne() async throws {
        let viewModel = makeViewModel()
        viewModel.continueAfterRestore()
        viewModel.page = .chooseCategories

        try await viewModel.next()

        #expect(viewModel.page == .setUpAutomation)
        #expect(viewModel.isFinished == false)
    }

    /// The page on screen must not disappear while the walkthrough closes.
    @Test func finishingKeepsThePages() async throws {
        let viewModel = makeViewModel()

        try await viewModel.skip()

        #expect(viewModel.pages == OnboardingViewModel.Page.allCases)
        #expect(viewModel.page == .howItWorks)
    }
}

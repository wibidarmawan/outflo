//
//  WalletsViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct WalletsViewModelTests {
    // MARK: - Fixtures

    private let container: AppContainer

    init() throws {
        let fixedNow = Date(timeIntervalSince1970: 1_797_000_000)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(
            store: try OutfloStore.makeContainer(inMemory: true),
            defaults: defaults,
            calendar: Calendar(identifier: .gregorian),
            now: { fixedNow }
        )
    }

    private func makeViewModel() -> WalletsViewModel {
        WalletsViewModel(
            getWalletBalances: container.getWalletBalances,
            settingsStore: container.makeSettingsStore(),
            changes: StoreChangeSignal(center: NotificationCenter())
        )
    }

    // MARK: - Tests

    @Test func walletsTotalSumsBalances() async throws {
        _ = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        _ = try await container.addWallet(preset: nil, name: "Arisan", balance: 50_000)
        let viewModel = makeViewModel()

        await viewModel.load()

        #expect(viewModel.hasLoaded)
        #expect(viewModel.balances.map(\.wallet.name) == ["BCA", "Arisan"])
        #expect(viewModel.total == 150_000)
    }

    @Test func amountVisibilityIsSharedAndStored() {
        let store = container.makeSettingsStore()
        let wallets = container.makeWalletsViewModel(settingsStore: store)
        let detail = container.makeWalletDetailViewModel(walletID: UUID(), language: .english, settingsStore: store)
        let summary = container.makeSummaryViewModel(settingsStore: store)
        #expect(!wallets.hidesAmounts)

        detail.toggleAmountVisibility()
        #expect(wallets.hidesAmounts && detail.hidesAmounts && summary.hidesAmounts)
        #expect(container.makeSettingsStore().settings.hidesAmounts)

        summary.toggleAmountVisibility()
        #expect(!wallets.hidesAmounts)
    }
}

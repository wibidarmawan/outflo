//
//  AddWalletViewModelTests.swift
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
@Suite struct AddWalletViewModelTests {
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

    private func makeViewModel() -> AddWalletViewModel {
        AddWalletViewModel(language: .english, addWallet: container.addWallet)
    }

    // MARK: - Tests

    @Test func presetsAreGroupedByTypeWithOneCustomEntry() {
        let viewModel = makeViewModel()

        #expect(viewModel.presetsByType.map(\.type) == WalletType.allCases)
        #expect(viewModel.presetsByType.last?.entries == [.custom])
        #expect(viewModel.presetsByType.first?.entries.first == .preset(WalletPresets.bca))
    }

    @Test func addWalletPresetNeedsOnlyBalance() async throws {
        let gopay = try #require(WalletPresets.preset(key: "gopay"))
        let viewModel = makeViewModel()
        viewModel.select(.preset(gopay))

        #expect(viewModel.selectedPreset == gopay)
        #expect(!viewModel.isCustom)
        #expect(!viewModel.canSave)
        viewModel.balanceText = "25,000"
        #expect(viewModel.canSave)

        try await viewModel.save()

        let wallets = try await container.getWallets()
        #expect(wallets.map(\.name) == ["GoPay"])
        #expect(wallets.first?.openingBalance == 25_000)
        #expect(wallets.first?.presetKey == "gopay")
    }

    @Test func addCustomWalletNeedsName() async throws {
        let viewModel = makeViewModel()
        viewModel.select(.custom)
        viewModel.balanceText = "10,000"

        #expect(viewModel.isCustom)
        #expect(viewModel.selectedPreset == nil)
        #expect(!viewModel.canSave)
        viewModel.name = "   "
        #expect(!viewModel.canSave)
        viewModel.name = "Arisan"
        #expect(viewModel.canSave)

        try await viewModel.save()

        let wallets = try await container.getWallets()
        #expect(wallets.map(\.name) == ["Arisan"])
        #expect(wallets.first?.type == .other)
    }

    @Test func addWalletRejectsNegativeBalance() {
        let viewModel = makeViewModel()
        viewModel.select(.preset(WalletPresets.bca))

        viewModel.balanceText = "-5"

        #expect(!viewModel.canSave)
    }

    @Test func addWalletSurfacesDuplicateName() async throws {
        _ = try await container.addWallet(preset: nil, name: "Arisan", balance: 0)
        let viewModel = makeViewModel()
        viewModel.select(.custom)
        viewModel.name = "arisan"
        viewModel.balanceText = "0"

        await #expect(throws: DomainError.duplicateWalletName) {
            try await viewModel.save()
        }
    }
}

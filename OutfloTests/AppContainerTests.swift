//
//  AppContainerTests.swift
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
@Suite struct AppContainerTests {
    private nonisolated static let fixedDate = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func intentPathStoresAndCountsPending() async throws {
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(store: store, defaults: defaults, now: { Self.fixedDate })
        let notification = IncomingNotification(
            title: "Financial Diary",
            body: "You spent IDR 7,500.00 at Groceries.",
            date: Self.fixedDate
        )

        _ = try await container.logNotification(notification)

        #expect(try await container.getReviewCounts().waiting == 1)
    }

    @Test func activationMovesStrayBCACategoryIntoPresets() async throws {
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(store: store, defaults: defaults, now: { Self.fixedDate })
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        container.makeSettingsStore().update { $0.hasCompletedCategorySetup = true }
        let stray = Domain.Category(name: "Food & Beverage", origin: .bca, colorKey: .orange, symbolName: "fork.knife", kind: .expense)
        try await SwiftDataCategoryRepository(modelContainer: store).save(stray)

        await container.finishCategoryMigrationIfNeeded()

        let categories = try await container.getCategories()
        #expect(categories.contains { $0.origin == .bca } == false)
        #expect(categories.contains { $0.id == stray.id } == false)
    }

    @Test func intentPathRefusesWhenStoreFailed() async throws {
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(store: store, defaults: defaults, storeFailed: true, now: { Self.fixedDate })
        let notification = IncomingNotification(
            title: "Financial Diary",
            body: "You spent IDR 7,500.00 at Groceries.",
            date: Self.fixedDate
        )

        await #expect(throws: StoreUnavailableError.self) {
            try await container.logNotification(notification)
        }

        #expect(try await container.getReviewCounts().waiting == 0)
        #expect(try await container.getIntakeStatus().lastReceivedAt == nil)
    }

    @Test func containerWiresWalletUseCases() async throws {
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(store: store, defaults: defaults, now: { Self.fixedDate })

        let wallet = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 250_000)

        let balances = try await container.getWalletBalances()
        #expect(balances == [WalletBalance(wallet: wallet, balance: 250_000)])
    }

    @Test func containerWiresCategoryPresets() async throws {
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(store: store, defaults: defaults, now: { Self.fixedDate })

        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)

        #expect(try await container.getCategories().count == 8)
    }

    @Test func containerReadsAppName() async throws {
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(store: store, defaults: defaults, now: { Self.fixedDate })
        let created = try await container.addWallet(preset: nil, name: "GoPay", balance: 0)
        let gopay = try await container.updateWalletSourceApps(walletID: created.id, appNames: ["GoPay"])
        let notification = IncomingNotification(
            title: "GoPay",
            body: "Pembayaran Rp20.000 ke Toko A",
            date: Self.fixedDate,
            appName: "GoPay"
        )

        let result = try await container.logNotification(notification)

        guard case .stored(let transaction) = result else {
            Issue.record("Expected stored transaction, got \(result)")
            return
        }
        #expect(transaction.parseResult == .unrecognized)
        #expect(transaction.amount == 20_000)
        #expect(transaction.kind == .expense)
        #expect(transaction.walletID == gopay.id)
    }
}

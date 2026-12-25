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

    /// Keeps the Simulator app's real safety copy out of the tests; made only when a copy is staged.
    private let safetyCopyDirectory = URL.temporaryDirectory.appending(path: "AppContainerTests-\(UUID().uuidString)")

    @Test func intentPathStoresAndCountsPending() async throws {
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(store: store, defaults: defaults, safetyCopyDirectory: safetyCopyDirectory, now: { Self.fixedDate })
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
        let container = AppContainer(store: store, defaults: defaults, storeFailed: true, safetyCopyDirectory: safetyCopyDirectory, now: { Self.fixedDate })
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
        let container = AppContainer(store: store, defaults: defaults, safetyCopyDirectory: safetyCopyDirectory, now: { Self.fixedDate })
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

    // MARK: - Interrupted restore

    @Test func notificationSettlesFirst() async throws {
        defer { try? FileManager.default.removeItem(at: safetyCopyDirectory) }
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(
            store: store, defaults: defaults, safetyCopyDirectory: safetyCopyDirectory, now: { Self.fixedDate }
        )
        // As a crash right after saving leaves it: the old data staged, the new data in the store.
        let oldData = Self.makeBackup(OutfloRecords(categories: [Self.makeCategory(name: "Old", colorKey: .orange)]))
        let safetyCopies = FileSafetyCopyStore(directory: safetyCopyDirectory)
        try safetyCopies.stage(JSONBackupCoder().encode(oldData))
        let restored = Self.makeCategory(name: "Restored", colorKey: .teal)
        try await SwiftDataRecordsRepository(modelContainer: store).replaceAll(with: OutfloRecords(categories: [restored]))
        let settingsStore = container.makeSettingsStore()
        let notification = IncomingNotification(
            title: "Financial Diary",
            body: "You spent IDR 7,500.00 at Groceries.",
            date: Self.fixedDate
        )

        let result = try await container.logNotification(notification)

        guard case .stored(let transaction) = result else {
            Issue.record("Expected stored transaction, got \(result)")
            return
        }
        let safetyCopy = try #require(try safetyCopies.current())
        #expect(try JSONBackupCoder().decode(safetyCopy) == oldData)
        #expect(try safetyCopies.staged() == nil)
        #expect(try await container.getCategories().contains(restored))
        #expect(try await container.getPendingTransactions().map(\.id) == [transaction.id])
        #expect(!settingsStore.settings.hasCompletedCategorySetup)
        settingsStore.reload()
        #expect(settingsStore.settings.hasCompletedCategorySetup)
    }

    @Test func failedSettlingStillStoresTheNotification() async throws {
        defer { try? FileManager.default.removeItem(at: safetyCopyDirectory) }
        // A folder where the staged file should be: present, but not readable as one.
        try FileManager.default.createDirectory(
            at: safetyCopyDirectory.appending(path: "staged.json"), withIntermediateDirectories: true
        )
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(
            store: store, defaults: defaults, safetyCopyDirectory: safetyCopyDirectory, now: { Self.fixedDate }
        )
        let notification = IncomingNotification(
            title: "Financial Diary",
            body: "You spent IDR 7,500.00 at Groceries.",
            date: Self.fixedDate
        )

        _ = try await container.logNotification(notification)

        #expect(try await container.getReviewCounts().waiting == 1)
        #expect(await !container.settleInterruptedRestore())
    }

    @Test func settlingWaitsWhileStoreFailed() async throws {
        defer { try? FileManager.default.removeItem(at: safetyCopyDirectory) }
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(
            store: store, defaults: defaults, storeFailed: true, safetyCopyDirectory: safetyCopyDirectory,
            now: { Self.fixedDate }
        )
        let oldData = Self.makeBackup(OutfloRecords(categories: [Self.makeCategory(name: "Old", colorKey: .orange)]))
        let safetyCopies = FileSafetyCopyStore(directory: safetyCopyDirectory)
        let contents = try JSONBackupCoder().encode(oldData)
        try safetyCopies.stage(contents)

        #expect(await !container.settleInterruptedRestore())

        #expect(try safetyCopies.staged() == contents)
        #expect(try safetyCopies.current() == nil)
    }

    @Test func migrationKeepsRestoredCategories() async throws {
        defer { try? FileManager.default.removeItem(at: safetyCopyDirectory) }
        let store = try OutfloStore.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(
            store: store, defaults: defaults, safetyCopyDirectory: safetyCopyDirectory, now: { Self.fixedDate }
        )
        let expenseOther = CategoryPresets.other(.expense)
        let restored = [
            Self.makeCategory(name: "Pets", colorKey: .pink),
            Domain.Category(
                name: expenseOther.name, origin: .preset, colorKey: expenseOther.colorKey,
                symbolName: expenseOther.symbolName, kind: expenseOther.kind, presetKey: expenseOther.key
            ),
        ]
        let preview = try await container.previewRestore(.checked(Self.makeBackup(OutfloRecords(categories: restored))))
        #expect(try await container.restoreBackup(preview) == .restored)

        #expect(await container.settleInterruptedRestore())
        await container.finishCategoryMigrationIfNeeded()

        let categories = try await container.getCategories()
        let added = categories.filter { category in !restored.contains(category) }
        #expect(categories.count == restored.count + 1)
        #expect(added.map(\.presetKey) == [CategoryPresets.other(.income).key])
    }

    // MARK: - Helpers

    private static func makeCategory(name: String, colorKey: CategoryColorKey) -> Domain.Category {
        Domain.Category(name: name, origin: .user, colorKey: colorKey, symbolName: "tag.fill")
    }

    private static func makeBackup(_ records: OutfloRecords) -> Backup {
        Backup(records: records, dismissedTransferPairs: [], exportedAt: fixedDate, appVersion: "1.0")
    }
}

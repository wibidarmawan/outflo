//
//  UserDefaultsRepositoryTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import Testing

@Suite struct UserDefaultsRepositoryTests {
    private func makeDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "test-\(UUID())"))
    }

    @Test func firstLoadReturnsDefaults() throws {
        let settings = UserDefaultsSettingsRepository(defaults: try makeDefaults()).load()

        #expect(settings.language == .english)
        #expect(settings.theme == .dark)
        #expect(settings.summaryChartMode == .categories)
        #expect(settings.hasCompletedOnboarding == false)
    }

    @Test func settingsDefaultsAndRoundTrip() throws {
        let defaults = try makeDefaults()
        let fresh = UserDefaultsSettingsRepository(defaults: defaults).load()
        #expect(fresh.summaryKind == .expense)
        #expect(fresh.hasCompletedWalletSetup == false)

        let changed = AppSettings(
            language: .indonesian,
            theme: .system,
            summaryChartMode: .daily,
            hasCompletedOnboarding: true,
            summaryKind: .income,
            hasCompletedWalletSetup: true
        )

        UserDefaultsSettingsRepository(defaults: defaults).save(changed)

        #expect(UserDefaultsSettingsRepository(defaults: defaults).load() == changed)
    }

    @Test func settingsCategorySetupDefaultsAndRoundTrip() throws {
        let defaults = try makeDefaults()
        let repository = UserDefaultsSettingsRepository(defaults: defaults)

        let fresh = repository.load()
        #expect(fresh.hasCompletedCategorySetup == false)

        var updated = fresh
        updated.hasCompletedCategorySetup = true
        repository.save(updated)

        let reloaded = repository.load()
        #expect(reloaded.hasCompletedCategorySetup == true)
        #expect(reloaded.hasCompletedOnboarding == false)
        #expect(reloaded.hasCompletedWalletSetup == false)
    }

    @Test func hidesAmountsDefaultsToFalseAndRoundTrips() throws {
        let defaults = try makeDefaults()
        let repository = UserDefaultsSettingsRepository(defaults: defaults)
        // Settings stored before the key existed.
        defaults.set(AppLanguage.indonesian.rawValue, forKey: "outflo.settings.language")
        var settings = repository.load()
        #expect(settings.hidesAmounts == false)
        #expect(settings.language == .indonesian)

        settings.hidesAmounts = true
        repository.save(settings)

        #expect(repository.load() == settings)
    }

    @Test func intakeStatusCountsIgnored() async throws {
        let defaults = try makeDefaults()
        let repository = UserDefaultsIntakeStatusRepository(defaults: defaults)
        let first = Date(timeIntervalSince1970: 1_800_000_000)
        let last = first.addingTimeInterval(120)

        try await repository.recordReceived(at: first, ignored: true)
        try await repository.recordReceived(at: first.addingTimeInterval(60), ignored: false)
        try await repository.recordReceived(at: last, ignored: true)

        let status = try await UserDefaultsIntakeStatusRepository(defaults: defaults).status()
        #expect(status.ignoredCount == 2)
        #expect(status.lastReceivedAt == last)
    }

    @Test func freshIntakeStatusIsEmpty() async throws {
        let status = try await UserDefaultsIntakeStatusRepository(defaults: try makeDefaults()).status()

        #expect(status == IntakeStatus())
    }

    @Test func dismissedPairsRoundTrip() throws {
        let defaults = try makeDefaults()
        let pairA = TransferPair(outgoingID: UUID(), incomingID: UUID())
        let pairB = TransferPair(outgoingID: UUID(), incomingID: UUID())
        let repository = UserDefaultsTransferDismissalRepository(defaults: defaults)

        #expect(repository.dismissedPairs().isEmpty)

        repository.dismiss(pairA)
        repository.dismiss(pairB)
        repository.dismiss(pairA)

        let reloaded = UserDefaultsTransferDismissalRepository(defaults: defaults)
        #expect(reloaded.dismissedPairs() == [pairA, pairB])

        defaults.set(
            ["not-a-pair", "bad|uuid", "\(pairA.outgoingID.uuidString)|\(pairA.incomingID.uuidString)"],
            forKey: "dismissedTransferPairs"
        )
        #expect(reloaded.dismissedPairs() == [pairA])
    }

    @Test func replacingPairsForgetsTheOldOnes() throws {
        let defaults = try makeDefaults()
        let kept = TransferPair(outgoingID: UUID(), incomingID: UUID())
        let new = TransferPair(outgoingID: UUID(), incomingID: UUID())
        let repository = UserDefaultsTransferDismissalRepository(defaults: defaults)
        repository.dismiss(TransferPair(outgoingID: UUID(), incomingID: UUID()))
        repository.dismiss(kept)

        repository.replaceAll(with: [kept, new])
        #expect(UserDefaultsTransferDismissalRepository(defaults: defaults).dismissedPairs() == [kept, new])

        repository.replaceAll(with: [])
        #expect(UserDefaultsTransferDismissalRepository(defaults: defaults).dismissedPairs().isEmpty)
    }

    @Test func exportDateSurvivesReload() throws {
        let defaults = try makeDefaults()
        let date = Date(timeIntervalSince1970: 1_800_000_000.5)
        let repository = UserDefaultsExportHistoryRepository(defaults: defaults)
        #expect(repository.lastExportedAt() == nil)

        repository.recordExport(at: date)

        #expect(UserDefaultsExportHistoryRepository(defaults: defaults).lastExportedAt() == date)
        #expect(defaults.object(forKey: "outflo.backup.lastExportedAt") as? Date == date)
    }
}

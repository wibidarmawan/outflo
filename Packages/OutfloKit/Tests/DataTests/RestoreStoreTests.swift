//
//  RestoreStoreTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

@testable import Data
@testable import Domain
import Foundation
import SwiftData
import Testing

/// Restoring from end to end on a store on disk, with repositories that live across the restores.
@Suite struct RestoreStoreTests {
    private static let fixedNow = Date(timeIntervalSinceReferenceDate: 789_000_000)

    private let directory = URL.temporaryDirectory.appending(path: "RestoreStoreTests-\(UUID().uuidString)")
    private let records: SwiftDataRecordsRepository
    private let debts: SwiftDataDebtRepository
    private let categoryRules: SwiftDataCategoryRuleRepository
    private let moneyOwed: SwiftDataMoneyOwedRepository
    private let fixedAssets: SwiftDataFixedAssetRepository
    private let dismissals: UserDefaultsTransferDismissalRepository
    private let settings: UserDefaultsSettingsRepository
    private let safetyCopies: FileSafetyCopyStore
    private let queue = SerialQueue()

    init() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let schema = try OutfloStore.makeContainer(inMemory: true).schema
        let storeURL = directory.appending(path: "Outflo.store")
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        records = SwiftDataRecordsRepository(modelContainer: container)
        debts = SwiftDataDebtRepository(modelContainer: container)
        categoryRules = SwiftDataCategoryRuleRepository(modelContainer: container)
        moneyOwed = SwiftDataMoneyOwedRepository(modelContainer: container)
        fixedAssets = SwiftDataFixedAssetRepository(modelContainer: container)
        dismissals = UserDefaultsTransferDismissalRepository(defaults: defaults)
        settings = UserDefaultsSettingsRepository(defaults: defaults)
        safetyCopies = FileSafetyCopyStore(directory: directory.appending(path: "SafetyCopy"))
    }

    @Test func restoredDataIsReadAndEditedAndThePreviousDataComesBackTwice() async throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let previous = BackupFixtures.full
        let file = Backup(
            records: BackupFixtures.replacement,
            dismissedTransferPairs: [TransferPair(outgoingID: UUID(), incomingID: UUID())],
            exportedAt: Self.fixedNow,
            appVersion: "1.0"
        )
        try await records.replaceAll(with: previous.records)
        dismissals.replaceAll(with: previous.dismissedTransferPairs)
        // Read everything first, so each repository holds what the restore replaces.
        try await expectStored(previous.records, dismissed: previous.dismissedTransferPairs)

        #expect(try await restore(.file(JSONBackupCoder().encode(file))) == .restored)

        try await expectStored(file.records, dismissed: file.dismissedTransferPairs)

        var debt = try #require(file.records.debts.first)
        debt.name = "Edited"
        try await debts.save(debt)

        let edited = replacingDebt(debt, in: file.records)
        try await expectStored(edited, dismissed: file.dismissedTransferPairs)

        #expect(try await restore(.safetyCopy) == .restored)
        try await expectStored(previous.records, dismissed: previous.dismissedTransferPairs)

        #expect(try await restore(.safetyCopy) == .restored)
        try await expectStored(edited, dismissed: file.dismissedTransferPairs)
    }

    // MARK: - Helpers

    /// Previews `source` and agrees to it.
    private func restore(_ source: RestoreSource) async throws -> RestoreResult {
        let preview = try await PreviewRestore(
            records: records, dismissals: dismissals, coder: JSONBackupCoder(), safetyCopies: safetyCopies,
            settings: settings, queue: queue, appVersion: "1.0", now: { Self.fixedNow }
        )(source)
        return try await RestoreBackup(
            records: records, dismissals: dismissals, coder: JSONBackupCoder(), safetyCopies: safetyCopies,
            settings: settings, queue: queue, appVersion: "1.0", now: { Self.fixedNow }
        )(preview)
    }

    /// Expects every table, what the other repositories read, the dismissed pairs and no staged copy.
    private func expectStored(
        _ expected: OutfloRecords,
        dismissed: Set<TransferPair>,
        sourceLocation: SourceLocation = #_sourceLocation
    ) async throws {
        #expect(try await records.all() == expected, sourceLocation: sourceLocation)
        // `OutfloRecords` sorts by id, so the order a repository returns doesn't matter.
        #expect(try await OutfloRecords(debts: debts.all()).debts == expected.debts, sourceLocation: sourceLocation)
        for debt in expected.debts {
            let payments = try await debts.payments(debtID: debt.id)
            #expect(
                OutfloRecords(debtPayments: payments).debtPayments == expected.debtPayments.filter { $0.debtID == debt.id },
                sourceLocation: sourceLocation
            )
        }
        #expect(
            try await OutfloRecords(categoryRules: categoryRules.all()).categoryRules == expected.categoryRules,
            sourceLocation: sourceLocation
        )
        #expect(
            try await OutfloRecords(moneyOwed: moneyOwed.all()).moneyOwed == expected.moneyOwed,
            sourceLocation: sourceLocation
        )
        #expect(
            try await OutfloRecords(fixedAssets: fixedAssets.all()).fixedAssets == expected.fixedAssets,
            sourceLocation: sourceLocation
        )
        #expect(dismissals.dismissedPairs() == dismissed, sourceLocation: sourceLocation)
        #expect(try safetyCopies.staged() == nil, sourceLocation: sourceLocation)
    }

    /// `records` with `debt` in place of the debt that has its id.
    private func replacingDebt(_ debt: Debt, in records: OutfloRecords) -> OutfloRecords {
        OutfloRecords(
            transactions: records.transactions, categories: records.categories, categoryRules: records.categoryRules,
            wallets: records.wallets, debts: records.debts.map { $0.id == debt.id ? debt : $0 },
            debtPayments: records.debtPayments, moneyOwed: records.moneyOwed, fixedAssets: records.fixedAssets
        )
    }
}

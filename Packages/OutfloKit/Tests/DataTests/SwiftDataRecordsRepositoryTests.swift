//
//  SwiftDataRecordsRepositoryTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

@testable import Data
import Domain
import Foundation
import SwiftData
import Synchronization
import Testing

@Suite struct SwiftDataRecordsRepositoryTests {
    private let records = BackupFixtures.full.records
    private let replacement = BackupFixtures.replacement

    @Test func readsEveryKind() async throws {
        let container = try OutfloStore.makeContainer(inMemory: true)
        try await save(records, in: container)

        let stored = try await SwiftDataRecordsRepository(modelContainer: container).all()

        #expect(stored == records)
        #expect(!stored.isEmpty)
    }

    @Test func emptyStoreIsEmpty() async throws {
        let container = try OutfloStore.makeContainer(inMemory: true)

        let stored = try await SwiftDataRecordsRepository(modelContainer: container).all()

        #expect(stored.isEmpty)
        #expect(stored == OutfloRecords())
    }

    @Test func readsChangesSavedAfterAnEarlierRead() async throws {
        let container = try OutfloStore.makeContainer(inMemory: true)
        let transactions = SwiftDataTransactionRepository(modelContainer: container)
        let repository = SwiftDataRecordsRepository(modelContainer: container)
        var transaction = try #require(records.transactions.first)
        try await transactions.save(transaction)
        _ = try await repository.all()

        transaction.note = "Changed"
        try await transactions.save(transaction)

        #expect(try await repository.all().transactions == [transaction])
    }

    @Test func orderDoesNotMatter() {
        let reversed = OutfloRecords(
            transactions: records.transactions.reversed(),
            categories: records.categories.reversed(),
            categoryRules: records.categoryRules.reversed(),
            wallets: records.wallets.reversed(),
            debts: records.debts.reversed(),
            debtPayments: records.debtPayments.reversed(),
            moneyOwed: records.moneyOwed.reversed(),
            fixedAssets: records.fixedAssets.reversed()
        )

        #expect(reversed == records)
    }

    @Test func sameDataIgnoresWhenAndByWhichVersionItWasMade() {
        let full = BackupFixtures.full
        let later = Backup(
            records: full.records,
            dismissedTransferPairs: full.dismissedTransferPairs,
            exportedAt: full.exportedAt.addingTimeInterval(60),
            appVersion: "2.0"
        )
        let withoutPairs = Backup(
            records: full.records,
            dismissedTransferPairs: [],
            exportedAt: full.exportedAt,
            appVersion: full.appVersion
        )
        let withoutRecords = Backup(
            records: OutfloRecords(),
            dismissedTransferPairs: full.dismissedTransferPairs,
            exportedAt: full.exportedAt,
            appVersion: full.appVersion
        )

        #expect(full.hasSameData(as: later))
        #expect(!full.hasSameData(as: withoutPairs))
        #expect(!full.hasSameData(as: withoutRecords))
    }

    /// Fails when a table or property is added, so it can't be forgotten in the backup.
    /// Then update `OutfloRecords`, `BackupFileV1` (and the format version) and `BackupFixtures`, and after them this list.
    @Test func schemaHoldsOnlyWhatTheBackupKnows() throws {
        let expected: [String: Set<String>] = [
            "TransactionModel": [
                "id", "amount", "date", "categoryID", "note", "status", "source", "parseResult", "rawText",
                "possibleDuplicate", "createdAt", "kind", "walletID", "destinationWalletID", "label",
                "categoryGuessed", "possiblePromo", "counterpartRawText", "pairedRawText", "pairedDate", "moneyOwedID",
            ],
            "CategoryModel": ["id", "name", "origin", "colorKey", "symbolName", "kind", "presetKey"],
            "CategoryRuleModel": ["id", "label", "kind", "categoryID"],
            "WalletModel": [
                "id", "name", "type", "presetKey", "colorKey", "symbolName", "openingBalance", "balanceStartDate",
                "sourceAppNames",
            ],
            "DebtModel": [
                "id", "name", "remainingAmount", "dueDate", "dueDay", "repeatsMonthly", "monthlyInstallment",
                "createdAt",
            ],
            "DebtPaymentModel": ["id", "debtID", "amount", "paidAt", "dueDate", "nextDueDate", "recordedAt"],
            "MoneyOwedModel": ["id", "name", "remainingAmount", "dueDate", "createdAt"],
            "FixedAssetModel": ["id", "name", "value", "valueDate", "purchasePrice", "createdAt"],
        ]

        let schema = try OutfloStore.makeContainer(inMemory: true).schema
        let actual = Dictionary(uniqueKeysWithValues: schema.entities.map { entity in
            (entity.name, Set(entity.storedProperties.map(\.name)))
        })

        #expect(Set(actual.keys) == Set(expected.keys))
        for (name, properties) in expected {
            #expect(actual[name] == properties, "\(name)")
        }
    }

    // MARK: - Replacing

    @Test func replaceLeavesExactlyTheNewRecords() async throws {
        try await withStoreOnDisk { open in
            let container = try open(true)
            try await save(records, in: container)
            let repository = SwiftDataRecordsRepository(modelContainer: container)
            #expect(try await repository.all() == records)

            try await repository.replaceAll(with: replacement)

            #expect(try await repository.all() == replacement)
            #expect(try await SwiftDataRecordsRepository(modelContainer: open(true)).all() == replacement)
        }
    }

    @Test func otherRepositoriesSeeTheNewRecords() async throws {
        try await withStoreOnDisk { open in
            let container = try open(true)
            try await save(records, in: container)
            let transactions = SwiftDataTransactionRepository(modelContainer: container)
            let categories = SwiftDataCategoryRepository(modelContainer: container)
            let wallets = SwiftDataWalletRepository(modelContainer: container)
            var transaction = try #require(replacement.transactions.first)
            let category = try #require(replacement.categories.first)
            var wallet = try #require(replacement.wallets.first)
            #expect(try await transactions.transaction(id: transaction.id) == records.transactions.first)
            #expect(try await transactions.all().count == records.transactions.count)
            #expect(try await categories.all().count == records.categories.count)
            #expect(try await wallets.wallet(id: wallet.id) == records.wallets.first)
            #expect(try await wallets.all().count == records.wallets.count)
            let repository = SwiftDataRecordsRepository(modelContainer: container)

            try await repository.replaceAll(with: replacement)

            #expect(try await transactions.transaction(id: transaction.id) == transaction)
            #expect(try await OutfloRecords(transactions: transactions.all()).transactions == replacement.transactions)
            #expect(try await OutfloRecords(categories: categories.all()).categories == replacement.categories)
            #expect(try await wallets.wallet(id: wallet.id) == wallet)
            #expect(try await OutfloRecords(wallets: wallets.all()).wallets == replacement.wallets)

            transaction.note = "Edited after the replacement"
            let editedCategory = Domain.Category(
                id: category.id, name: "Edited", origin: category.origin, colorKey: category.colorKey,
                symbolName: category.symbolName, kind: category.kind, presetKey: category.presetKey
            )
            wallet.name = "Edited"
            try await transactions.save(transaction)
            try await categories.save(editedCategory)
            try await wallets.save(wallet)

            let edited = OutfloRecords(
                transactions: [transaction] + replacement.transactions.dropFirst(),
                categories: [editedCategory] + replacement.categories.dropFirst(),
                categoryRules: replacement.categoryRules,
                wallets: [wallet] + replacement.wallets.dropFirst(),
                debts: replacement.debts,
                debtPayments: replacement.debtPayments,
                moneyOwed: replacement.moneyOwed,
                fixedAssets: replacement.fixedAssets
            )
            #expect(try await repository.all() == edited)
        }
    }

    @Test func failedReplaceKeepsEverything() async throws {
        try await withStoreOnDisk { open in
            try await save(records, in: open(true))
            let repository = try SwiftDataRecordsRepository(modelContainer: open(false))

            await #expect(throws: (any Error).self) {
                try await repository.replaceAll(with: replacement)
            }

            #expect(try await repository.all() == records)
            #expect(try await SwiftDataRecordsRepository(modelContainer: open(true)).all() == records)
        }
    }

    @Test func replaceSavesOnce() async throws {
        let container = try OutfloStore.makeContainer(inMemory: true)
        try await save(records, in: container)
        let saveCount = Mutex(0)
        // Other tests save at the same time, so only this container's saves count.
        let observer = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave, object: nil, queue: nil
        ) { notification in
            guard let context = notification.object as? ModelContext, context.container === container else { return }
            saveCount.withLock { $0 += 1 }
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        try await SwiftDataRecordsRepository(modelContainer: container).replaceAll(with: replacement)

        #expect(saveCount.withLock { $0 } == 1)
    }

    // MARK: - Helpers

    /// Runs `test` with a function that opens one store on disk; given false, every save to it fails.
    private func withStoreOnDisk(_ test: ((_ allowsSave: Bool) throws -> ModelContainer) async throws -> Void) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "outflo-records-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Outflo.store")
        let schema = try OutfloStore.makeContainer(inMemory: true).schema

        try await test { allowsSave in
            try ModelContainer(
                for: schema,
                configurations: [ModelConfiguration(schema: schema, url: storeURL, allowsSave: allowsSave)]
            )
        }
    }

    /// Stores `records` the way the app does, through the repository of each kind.
    private func save(_ records: OutfloRecords, in container: ModelContainer) async throws {
        try await SwiftDataTransactionRepository(modelContainer: container).saveAll(records.transactions)
        let categories = SwiftDataCategoryRepository(modelContainer: container)
        for category in records.categories {
            try await categories.save(category)
        }
        let rules = SwiftDataCategoryRuleRepository(modelContainer: container)
        for rule in records.categoryRules {
            try await rules.save(rule)
        }
        let wallets = SwiftDataWalletRepository(modelContainer: container)
        for wallet in records.wallets {
            try await wallets.save(wallet)
        }
        let debts = SwiftDataDebtRepository(modelContainer: container)
        for debt in records.debts {
            try await debts.save(debt)
            for payment in records.debtPayments where payment.debtID == debt.id {
                try await debts.save(debt, adding: payment)
            }
        }
        let moneyOwed = SwiftDataMoneyOwedRepository(modelContainer: container)
        for item in records.moneyOwed {
            try await moneyOwed.save(item)
        }
        let fixedAssets = SwiftDataFixedAssetRepository(modelContainer: container)
        for fixedAsset in records.fixedAssets {
            try await fixedAssets.save(fixedAsset)
        }
    }
}

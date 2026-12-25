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
import Testing

@Suite struct SwiftDataRecordsRepositoryTests {
    private let records = BackupFixtures.full.records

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
                "categoryGuessed", "possiblePromo", "counterpartRawText", "pairedRawText", "pairedDate",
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

    // MARK: - Helpers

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

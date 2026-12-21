//
//  SwiftDataRepositoryTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

@testable import Data
import Domain
import Foundation
import SwiftData
import Testing

@Suite struct SwiftDataRepositoryTests {
    private static let referenceDate = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeRepositories() throws -> (SwiftDataTransactionRepository, SwiftDataCategoryRepository) {
        let container = try OutfloStore.makeContainer(inMemory: true)
        return (SwiftDataTransactionRepository(modelContainer: container), SwiftDataCategoryRepository(modelContainer: container))
    }

    private func transaction(amount: Decimal? = 10_000, date: Date = referenceDate) -> Transaction {
        Transaction(
            amount: amount,
            date: date,
            categoryID: UUID(),
            note: "Indomaret",
            status: .pending,
            source: .notification,
            parseResult: amount == nil ? .unrecognized : .ok,
            rawText: "You spent IDR 10,000.00 at Groceries.",
            possibleDuplicate: true,
            createdAt: Self.referenceDate.addingTimeInterval(3)
        )
    }

    @Test func saveAndLoadRoundTrip() async throws {
        let (transactions, _) = try makeRepositories()
        let withAmount = transaction(amount: Decimal(string: "7500.5"))
        var withoutAmount = transaction(amount: nil)
        withoutAmount.categoryID = nil
        withoutAmount.note = nil

        try await transactions.save(withAmount)
        try await transactions.save(withoutAmount)

        #expect(try await transactions.transaction(id: withAmount.id) == withAmount)
        #expect(try await transactions.transaction(id: withoutAmount.id) == withoutAmount)
    }

    @Test func saveUpdatesExistingByID() async throws {
        let (transactions, _) = try makeRepositories()
        var original = transaction()
        try await transactions.save(original)
        original.amount = 99_000
        original.status = .confirmed

        try await transactions.save(original)

        #expect(try await transactions.all() == [original])
    }

    @Test func rangeQueryIsHalfOpen() async throws {
        let (transactions, _) = try makeRepositories()
        let start = Self.referenceDate
        let end = start.addingTimeInterval(3_600)
        let atStart = transaction(date: start)
        let inside = transaction(date: start.addingTimeInterval(60))
        let atEnd = transaction(date: end)
        for item in [atStart, inside, atEnd] {
            try await transactions.save(item)
        }

        let found = try await transactions.transactions(from: start, to: end)

        #expect(Set(found.map(\.id)) == [atStart.id, inside.id])
    }

    @Test func deleteRemoves() async throws {
        let (transactions, _) = try makeRepositories()
        let kept = transaction()
        let removed = transaction()
        try await transactions.save(kept)
        try await transactions.save(removed)

        try await transactions.delete(id: removed.id)

        #expect(try await transactions.all() == [kept])
    }

    @Test func deleteAllRemovesOnlyGivenIDs() async throws {
        let (transactions, _) = try makeRepositories()
        let kept = transaction()
        let firstRemoved = transaction(amount: 20_000)
        let secondRemoved = transaction(amount: 30_000)
        try await transactions.saveAll([kept, firstRemoved, secondRemoved])

        try await transactions.deleteAll(ids: [firstRemoved.id, secondRemoved.id, UUID()])

        #expect(try await transactions.all() == [kept])

        try await transactions.deleteAll(ids: [])
        try await transactions.deleteAll(ids: [UUID()])
        #expect(try await transactions.all() == [kept])
    }

    @Test func saveAllInsertsAndUpdates() async throws {
        let (transactions, _) = try makeRepositories()
        var existing = transaction()
        try await transactions.save(existing)
        existing.status = .confirmed
        let added = transaction(amount: 20_000)

        try await transactions.saveAll([existing, added])

        #expect(try await transactions.transaction(id: existing.id)?.status == .confirmed)
        #expect(try await transactions.transaction(id: added.id) == added)
        #expect(try await transactions.all().count == 2)
    }

    @Test func uncategorizeClearsOnlyThatCategory() async throws {
        let (transactions, _) = try makeRepositories()
        let categoryID = UUID()
        var inCategory = transaction()
        inCategory.categoryID = categoryID
        let elsewhere = transaction()
        try await transactions.save(inCategory)
        try await transactions.save(elsewhere)

        try await transactions.uncategorize(categoryID: categoryID)

        #expect(try await transactions.transaction(id: inCategory.id)?.categoryID == nil)
        #expect(try await transactions.transaction(id: elsewhere.id)?.categoryID == elsewhere.categoryID)
    }

    @Test func categoryDeleteRemoves() async throws {
        let (_, categories) = try makeRepositories()
        let hobby = Domain.Category(name: "Hobby", origin: .user, colorKey: .pink, symbolName: "tag.fill")
        try await categories.save(hobby)

        try await categories.delete(id: hobby.id)

        #expect(try await categories.all().isEmpty)
    }

    // MARK: - Kinds and wallets

    @Test func transactionRoundTripsNewFields() async throws {
        let (transactions, _) = try makeRepositories()
        let transfer = Transaction(
            amount: 500_000,
            date: Self.referenceDate,
            status: .confirmed,
            source: .scan,
            parseResult: .ok,
            rawText: "raw",
            createdAt: Self.referenceDate,
            kind: .transfer,
            walletID: UUID(),
            destinationWalletID: UUID(),
            label: "Budi",
            categoryGuessed: true,
            possiblePromo: true,
            counterpartRawText: "other side"
        )
        let unknownKind = Transaction(
            amount: nil,
            date: Self.referenceDate,
            status: .pending,
            source: .notification,
            parseResult: .unrecognized,
            createdAt: Self.referenceDate,
            kind: nil
        )

        try await transactions.save(transfer)
        try await transactions.save(unknownKind)

        #expect(try await transactions.transaction(id: transfer.id) == transfer)
        #expect(try await transactions.transaction(id: unknownKind.id) == unknownKind)
    }

    @Test func updateCopiesNewFields() async throws {
        let (transactions, _) = try makeRepositories()
        var original = transaction()
        try await transactions.save(original)
        original.kind = .income
        original.walletID = UUID()
        original.label = "Salary"
        original.categoryGuessed = true
        original.possiblePromo = true
        original.counterpartRawText = "pair"

        try await transactions.save(original)

        #expect(try await transactions.all() == [original])
    }

    @Test func categoryRoundTripsKindAndPresetKey() async throws {
        let (_, categories) = try makeRepositories()
        let salary = Domain.Category(
            name: "Salary", origin: .preset, colorKey: .green, symbolName: "banknote", kind: .income, presetKey: "salary"
        )

        try await categories.save(salary)

        #expect(try await categories.all() == [salary])
    }

    @Test func legacyDefaultsMapToExpense() throws {
        let container = try OutfloStore.makeContainer(inMemory: true)
        let context = ModelContext(container)
        let legacyTransaction = TransactionModel(transaction())
        let legacyCategory = CategoryModel(
            Domain.Category(name: "Food", origin: .user, colorKey: .orange, symbolName: "fork.knife", kind: .income)
        )
        let bogusTransaction = TransactionModel(transaction())
        context.insert(legacyTransaction)
        context.insert(legacyCategory)
        context.insert(bogusTransaction)
        // A migrated row carries the declared column defaults.
        legacyTransaction.kind = "expense"
        legacyCategory.kind = "expense"
        bogusTransaction.kind = "bogus"
        try context.save()

        #expect(legacyTransaction.entity.kind == .expense)
        #expect(legacyTransaction.entity.walletID == nil)
        #expect(legacyTransaction.entity.categoryGuessed == false)
        #expect(legacyCategory.entity.kind == .expense)
        #expect(bogusTransaction.entity.kind == nil)
    }

    @Test func oldStoreMigratesToExpenseWithoutWallet() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "outflo-migration-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Outflo.store")
        let transactionID = UUID()
        let amount = Decimal(42_000)

        do {
            let legacySchema = Schema([LegacyStore.TransactionModel.self, LegacyStore.CategoryModel.self])
            let legacy = try ModelContainer(for: legacySchema, configurations: [ModelConfiguration(schema: legacySchema, url: storeURL)])
            let context = ModelContext(legacy)
            context.insert(LegacyStore.TransactionModel(id: transactionID, amount: amount, date: Self.referenceDate))
            context.insert(LegacyStore.CategoryModel(id: UUID(), name: "Food"))
            try context.save()
        }

        let schema = Schema([TransactionModel.self, CategoryModel.self, WalletModel.self])
        let migrated = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
        let context = ModelContext(migrated)
        let transactions = try context.fetch(FetchDescriptor<TransactionModel>()).map(\.entity)
        let categories = try context.fetch(FetchDescriptor<CategoryModel>()).map(\.entity)

        let transaction = try #require(transactions.first)
        #expect(transactions.count == 1)
        #expect(transaction.id == transactionID)
        #expect(transaction.amount == amount)
        #expect(transaction.note == "Indomaret")
        #expect(transaction.kind == .expense)
        #expect(transaction.walletID == nil)
        #expect(transaction.categoryGuessed == false)
        #expect(categories.map(\.kind) == [.expense])
        #expect(categories.map(\.name) == ["Food"])
    }

    @Test func walletRepositoryCRUD() async throws {
        let container = try OutfloStore.makeContainer(inMemory: true)
        let wallets = SwiftDataWalletRepository(modelContainer: container)
        var bca = Wallet(
            name: "BCA",
            type: .bank,
            presetKey: "bca",
            colorKey: .blue,
            symbolName: "building.columns.fill",
            openingBalance: Decimal(string: "1250000.50") ?? 0,
            balanceStartDate: Self.referenceDate,
            sourceAppNames: ["myBCA", "BCA mobile"]
        )

        try await wallets.save(bca)
        #expect(try await wallets.wallet(id: bca.id) == bca)

        bca.name = "BCA Main"
        try await wallets.save(bca)
        #expect(try await wallets.all() == [bca])

        try await wallets.delete(id: UUID())
        #expect(try await wallets.all().count == 1)

        try await wallets.delete(id: bca.id)
        #expect(try await wallets.all().isEmpty)
        #expect(try await wallets.wallet(id: bca.id) == nil)
    }

    @Test func walletUnknownRawValuesFallBack() throws {
        let model = WalletModel(
            Wallet(name: "X", type: .cash, colorKey: .pink, symbolName: "s", openingBalance: 0, balanceStartDate: Self.referenceDate)
        )
        model.type = "bogus"
        model.colorKey = "bogus"

        #expect(model.entity.type == .other)
        #expect(model.entity.colorKey == CategoryCatalog.rotation[0])
    }

    // MARK: - Category rules and presets

    @Test func categoryRuleRepositoryCRUD() async throws {
        let container = try OutfloStore.makeContainer(inMemory: true)
        let rules = SwiftDataCategoryRuleRepository(modelContainer: container)
        let categoryA = UUID()
        let categoryB = UUID()
        let categoryC = UUID()

        var firstA = CategoryRule(label: "Groceries", kind: .expense, categoryID: categoryA)
        let secondA = CategoryRule(label: "Minimarket", kind: .expense, categoryID: categoryA)
        let forB = CategoryRule(label: "PT MAJU", kind: .income, categoryID: categoryB)

        try await rules.save(firstA)
        try await rules.save(secondA)
        try await rules.save(forB)
        #expect(try await rules.all().count == 3)

        firstA.categoryID = categoryC
        try await rules.save(firstA)
        let afterUpdate = try await rules.all()
        #expect(afterUpdate.count == 3)
        #expect(afterUpdate.first { $0.id == firstA.id }?.categoryID == categoryC)

        firstA.categoryID = categoryA
        try await rules.save(firstA)

        try await rules.deleteAll(categoryID: categoryA)
        #expect(try await rules.all() == [forB])

        try await rules.delete(id: UUID())
        #expect(try await rules.all() == [forB])

        try await rules.delete(id: forB.id)
        #expect(try await rules.all().isEmpty)
    }

    @Test func presetCategoryRoundTrips() async throws {
        let (_, categories) = try makeRepositories()
        let salary = Domain.Category(
            name: "Salary",
            origin: .preset,
            colorKey: .green,
            symbolName: "banknote.fill",
            kind: .income,
            presetKey: "salary"
        )

        try await categories.save(salary)

        #expect(try await categories.all() == [salary])
    }

    @Test func concurrentIntakeStoresBoth() async throws {
        let container = try OutfloStore.makeContainer(inMemory: true)
        let transactions = SwiftDataTransactionRepository(modelContainer: container)
        let categories = SwiftDataCategoryRepository(modelContainer: container)
        let categoryRules = SwiftDataCategoryRuleRepository(modelContainer: container)
        let wallets = SwiftDataWalletRepository(modelContainer: container)
        let intake = LogTransactionFromNotification(
            transactions: transactions,
            categories: categories,
            categoryRules: categoryRules,
            wallets: wallets,
            intakeStatus: InMemoryIntakeStatusRepository(),
            bankParsers: [BCANotificationParser()],
            genericReader: GenericNotificationReader(),
            now: { Self.referenceDate }
        )
        let first = IncomingNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 31,000.00 at Food & Beverage.",
            date: Self.referenceDate
        )
        let second = IncomingNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 50,000.00 at Transportation.",
            date: Self.referenceDate.addingTimeInterval(1)
        )

        async let firstResult = intake(first)
        async let secondResult = intake(second)
        _ = try await (firstResult, secondResult)

        #expect(try await transactions.all().count == 2)
        #expect(try await categories.all().count == 2)
    }
}

/// Intake status kept in memory, for tests that do not exercise UserDefaults.
private actor InMemoryIntakeStatusRepository: IntakeStatusRepository {
    private var current = IntakeStatus()

    func status() -> IntakeStatus { current }

    func recordReceived(at date: Date, ignored: Bool) {
        current.lastReceivedAt = date
        if ignored {
            current.ignoredCount += 1
        }
    }
}

/// The store's models as they were before income and wallets, so a test can write an old store.
private enum LegacyStore {
    @Model
    final class TransactionModel {
        @Attribute(.unique) var id: UUID
        var amount: Decimal?
        var date: Date
        var categoryID: UUID?
        @Attribute(originalName: "place") var note: String?
        var status: String
        var source: String
        var parseResult: String
        var rawText: String?
        var possibleDuplicate: Bool
        var createdAt: Date

        init(id: UUID, amount: Decimal?, date: Date) {
            self.id = id
            self.amount = amount
            self.date = date
            note = "Indomaret"
            status = "confirmed"
            source = "notification"
            parseResult = "ok"
            possibleDuplicate = false
            createdAt = date
        }
    }

    @Model
    final class CategoryModel {
        @Attribute(.unique) var id: UUID
        var name: String
        var origin: String
        var colorKey: String
        var symbolName: String

        init(id: UUID, name: String) {
            self.id = id
            self.name = name
            origin = "user"
            colorKey = "orange"
            symbolName = "tag.fill"
        }
    }
}

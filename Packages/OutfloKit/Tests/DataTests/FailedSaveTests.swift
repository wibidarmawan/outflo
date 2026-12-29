//
//  FailedSaveTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 24/12/26.
//

@testable import Data
import Domain
import Foundation
import SwiftData
import Testing

/// A change left behind by a failed save would show up in later reads, and the next successful save would store it.
/// Every case gets its own repository, so one case's leftovers can't fail another.
@Suite struct FailedSaveTests {
    private static let referenceDate = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: - Transactions

    enum TransactionChange: CaseIterable {
        case insert, update, saveAll, delete, deleteAll, uncategorize
    }

    @Test(arguments: TransactionChange.allCases)
    func transactionsStayAsStored(after change: TransactionChange) async throws {
        let categoryID = UUID()
        let stored = [transaction(amount: 10_000, categoryID: categoryID), transaction(amount: 20_000, categoryID: categoryID)]
        let new = transaction(amount: 30_000, categoryID: categoryID)
        var updated = stored[0]
        updated.amount = 99_000

        try await withReadOnlyStore { container in
            try await SwiftDataTransactionRepository(modelContainer: container).saveAll(stored)
        } test: { container in
            let transactions = SwiftDataTransactionRepository(modelContainer: container)
            await #expect(throws: (any Error).self) {
                switch change {
                case .insert: try await transactions.save(new)
                case .update: try await transactions.save(updated)
                case .saveAll: try await transactions.saveAll([updated, new])
                case .delete: try await transactions.delete(id: stored[0].id)
                case .deleteAll: try await transactions.deleteAll(ids: stored.map(\.id))
                case .uncategorize: try await transactions.uncategorize(categoryID: categoryID)
                }
            }
            let remaining = try await transactions.all()
            #expect(sorted(remaining) == sorted(stored))
        }
    }

    @Test func moneyOwedWithItsTransactionStaysUnsaved() async throws {
        let item = MoneyOwed(name: "Budi", remainingAmount: 0, createdAt: Self.referenceDate)
        let loan = transaction(amount: 10_000, categoryID: UUID())

        try await withReadOnlyStore { _ in
        } test: { container in
            let items = SwiftDataMoneyOwedRepository(modelContainer: container)
            await #expect(throws: (any Error).self) { try await items.save(loan, with: item) }
            let remainingItems = try await items.all()
            let remainingRows = try await SwiftDataTransactionRepository(modelContainer: container).all()
            #expect(remainingItems.isEmpty)
            #expect(remainingRows.isEmpty)
        }
    }

    // MARK: - Wallets, categories and category rules

    enum RowChange: CaseIterable {
        case insert, update, delete
    }

    @Test(arguments: RowChange.allCases)
    func walletsStayAsStored(after change: RowChange) async throws {
        let stored = wallet(name: "BCA")
        var updated = stored
        updated.name = "BCA Main"

        try await withReadOnlyStore { container in
            try await SwiftDataWalletRepository(modelContainer: container).save(stored)
        } test: { container in
            let wallets = SwiftDataWalletRepository(modelContainer: container)
            await #expect(throws: (any Error).self) {
                switch change {
                case .insert: try await wallets.save(wallet(name: "Cash"))
                case .update: try await wallets.save(updated)
                case .delete: try await wallets.delete(id: stored.id)
                }
            }
            let remaining = try await wallets.all()
            #expect(remaining == [stored])
        }
    }

    @Test(arguments: RowChange.allCases)
    func categoriesStayAsStored(after change: RowChange) async throws {
        let stored = category(name: "Hobby")
        let updated = category(id: stored.id, name: "Hobbies")

        try await withReadOnlyStore { container in
            try await SwiftDataCategoryRepository(modelContainer: container).save(stored)
        } test: { container in
            let categories = SwiftDataCategoryRepository(modelContainer: container)
            await #expect(throws: (any Error).self) {
                switch change {
                case .insert: try await categories.save(category(name: "Pets"))
                case .update: try await categories.save(updated)
                case .delete: try await categories.delete(id: stored.id)
                }
            }
            let remaining = try await categories.all()
            #expect(remaining == [stored])
        }
    }

    enum CategoryRuleChange: CaseIterable {
        case insert, update, delete, deleteAll
    }

    @Test(arguments: CategoryRuleChange.allCases)
    func categoryRulesStayAsStored(after change: CategoryRuleChange) async throws {
        let categoryID = UUID()
        let stored = [
            CategoryRule(label: "Groceries", kind: .expense, categoryID: categoryID),
            CategoryRule(label: "Minimarket", kind: .expense, categoryID: categoryID),
        ]
        var updated = stored[0]
        updated.categoryID = UUID()

        try await withReadOnlyStore { container in
            let rules = SwiftDataCategoryRuleRepository(modelContainer: container)
            for rule in stored {
                try await rules.save(rule)
            }
        } test: { container in
            let rules = SwiftDataCategoryRuleRepository(modelContainer: container)
            await #expect(throws: (any Error).self) {
                switch change {
                case .insert: try await rules.save(CategoryRule(label: "PT MAJU", kind: .income, categoryID: categoryID))
                case .update: try await rules.save(updated)
                case .delete: try await rules.delete(id: stored[0].id)
                case .deleteAll: try await rules.deleteAll(categoryID: categoryID)
                }
            }
            let remaining = try await rules.all()
            #expect(sorted(remaining) == sorted(stored))
        }
    }

    // MARK: - Helpers

    /// Fills a store on disk through `seed`, then reopens it for `test` so that every save fails.
    private func withReadOnlyStore(
        seed: (ModelContainer) async throws -> Void,
        test: (ModelContainer) async throws -> Void
    ) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "outflo-failed-save-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Outflo.store")
        let schema = Schema([TransactionModel.self, CategoryModel.self, CategoryRuleModel.self, WalletModel.self, MoneyOwedModel.self])

        try await seed(ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)]))
        try await test(ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, url: storeURL, allowsSave: false)]
        ))
    }

    /// Repositories return rows in no particular order.
    private func sorted<Row: Identifiable>(_ rows: [Row]) -> [Row] where Row.ID == UUID {
        rows.sorted { $0.id.uuidString < $1.id.uuidString }
    }

    private func transaction(amount: Decimal, categoryID: UUID) -> Domain.Transaction {
        Domain.Transaction(
            amount: amount,
            date: Self.referenceDate,
            categoryID: categoryID,
            status: .confirmed,
            source: .notification,
            parseResult: .ok,
            createdAt: Self.referenceDate
        )
    }

    private func wallet(name: String) -> Wallet {
        Wallet(
            name: name,
            type: .bank,
            colorKey: .blue,
            symbolName: "building.columns.fill",
            openingBalance: 100_000,
            balanceStartDate: Self.referenceDate
        )
    }

    private func category(id: UUID = UUID(), name: String) -> Domain.Category {
        Domain.Category(id: id, name: name, origin: .user, colorKey: .pink, symbolName: "tag.fill")
    }
}

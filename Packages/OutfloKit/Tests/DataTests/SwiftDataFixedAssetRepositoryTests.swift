//
//  SwiftDataFixedAssetRepositoryTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import SwiftData
import Testing
@testable import Data

@Suite struct SwiftDataFixedAssetRepositoryTests {
    private static let referenceDate = Date(timeIntervalSince1970: 1_797_000_000)

    private func make(name: String = "Motor", purchasePrice: Decimal? = 19_500_000) -> FixedAsset {
        FixedAsset(
            name: name,
            value: 15_000_000,
            valueDate: Self.referenceDate,
            purchasePrice: purchasePrice,
            createdAt: Self.referenceDate.addingTimeInterval(-60)
        )
    }

    @Test(arguments: [Decimal(19_500_000), nil])
    func fixedAssetRepositoryCRUD(_ purchasePrice: Decimal?) async throws {
        let repository = SwiftDataFixedAssetRepository(modelContainer: try OutfloStore.makeContainer(inMemory: true))
        let other = make(name: "Laptop")
        var asset = make(purchasePrice: purchasePrice)
        asset.value = try #require(Decimal(string: "15000000.25"))
        try await repository.save(other)

        try await repository.save(asset)
        #expect(try await repository.fixedAsset(id: asset.id) == asset)

        asset.name = "Motor lama"
        asset.value = 14_500_000
        asset.valueDate = Self.referenceDate.addingTimeInterval(86_400)
        asset.purchasePrice = purchasePrice == nil ? 20_000_000 : nil
        try await repository.save(asset)
        #expect(try await repository.fixedAsset(id: asset.id) == asset)
        #expect(try await repository.all().count == 2)

        try await repository.delete(id: UUID())
        #expect(try await repository.all().count == 2)

        try await repository.delete(id: asset.id)
        #expect(try await repository.all() == [other])
        #expect(try await repository.fixedAsset(id: asset.id) == nil)
    }

    /// A change left behind by a failed save would show up in later reads, and the next successful save would store it.
    @Test func failedSaveLeavesNothingBehind() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "outflo-asset-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Outflo.store")
        let schema = Schema([FixedAssetModel.self])
        let stored = make()
        var updated = stored
        updated.value = 14_500_000
        let writable = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
        try await SwiftDataFixedAssetRepository(modelContainer: writable).save(stored)
        let readOnly = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, url: storeURL, allowsSave: false)]
        )
        let repository = SwiftDataFixedAssetRepository(modelContainer: readOnly)

        await #expect(throws: (any Error).self) { try await repository.save(updated) }
        #expect(try await repository.all() == [stored])
        await #expect(throws: (any Error).self) { try await repository.save(make(name: "New")) }
        #expect(try await repository.all() == [stored])
        await #expect(throws: (any Error).self) { try await repository.delete(id: stored.id) }
        #expect(try await repository.all() == [stored])
    }

    @Test func storeFromBeforeFixedAssetsOpens() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "outflo-asset-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Outflo.store")
        let oldModels: [any PersistentModel.Type] = [
            TransactionModel.self, CategoryModel.self, CategoryRuleModel.self, WalletModel.self, DebtModel.self,
            DebtPaymentModel.self, MoneyOwedModel.self,
        ]
        let debt = Debt(
            name: "Bank",
            remainingAmount: 4_500_000,
            dueDate: Self.referenceDate,
            dueDay: 11,
            repeatsMonthly: true,
            monthlyInstallment: 500_000,
            createdAt: Self.referenceDate
        )
        let moneyOwed = MoneyOwed(name: "Budi", remainingAmount: 500_000, createdAt: Self.referenceDate)

        do {
            let schema = Schema(oldModels)
            let old = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
            let context = ModelContext(old)
            context.insert(DebtModel(debt))
            context.insert(MoneyOwedModel(moneyOwed))
            try context.save()
        }

        let schema = Schema(oldModels + [FixedAssetModel.self])
        let updated = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
        let repository = SwiftDataFixedAssetRepository(modelContainer: updated)

        #expect(try await SwiftDataDebtRepository(modelContainer: updated).all() == [debt])
        #expect(try await SwiftDataMoneyOwedRepository(modelContainer: updated).all() == [moneyOwed])
        #expect(try await repository.all().isEmpty)
        let asset = make()
        try await repository.save(asset)
        #expect(try await repository.all() == [asset])
    }
}

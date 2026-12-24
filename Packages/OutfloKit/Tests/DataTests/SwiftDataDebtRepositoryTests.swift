//
//  SwiftDataDebtRepositoryTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation
import SwiftData
import Testing
@testable import Data

@Suite struct SwiftDataDebtRepositoryTests {
    private static let referenceDate = Date(timeIntervalSince1970: 1_797_000_000)

    @Test(arguments: [Decimal(string: "1250000.50"), nil])
    func debtRepositoryCRUD(_ installment: Decimal?) async throws {
        let debts = SwiftDataDebtRepository(modelContainer: try OutfloStore.makeContainer(inMemory: true))
        var debt = Debt(
            name: "Pinjaman Bank",
            remainingAmount: try #require(Decimal(string: "4500000.25")),
            dueDate: Self.referenceDate,
            dueDay: 31,
            repeatsMonthly: true,
            monthlyInstallment: installment,
            createdAt: Self.referenceDate.addingTimeInterval(-60)
        )

        try await debts.save(debt)
        #expect(try await debts.debt(id: debt.id) == debt)

        debt.name = "Bank"
        debt.remainingAmount = 0
        debt.dueDate = Self.referenceDate.addingTimeInterval(86_400)
        debt.dueDay = 5
        debt.repeatsMonthly = false
        debt.monthlyInstallment = installment == nil ? 1 : nil
        try await debts.save(debt)
        #expect(try await debts.all() == [debt])

        try await debts.delete(id: UUID())
        #expect(try await debts.all().count == 1)

        try await debts.delete(id: debt.id)
        #expect(try await debts.all().isEmpty)
        #expect(try await debts.debt(id: debt.id) == nil)
    }

    /// A change left behind by a failed save would be read back by the retry, which would then record the payment twice.
    @Test func failedSaveLeavesNothingBehind() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "outflo-debts-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Outflo.store")
        let schema = Schema([DebtModel.self])
        let debt = Debt(
            name: "Bank",
            remainingAmount: 4_500_000,
            dueDate: Self.referenceDate,
            dueDay: 11,
            repeatsMonthly: true,
            monthlyInstallment: 500_000,
            createdAt: Self.referenceDate
        )
        let writable = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
        try await SwiftDataDebtRepository(modelContainer: writable).save(debt)
        let readOnly = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, url: storeURL, allowsSave: false)]
        )
        let debts = SwiftDataDebtRepository(modelContainer: readOnly)
        var paid = debt
        paid.remainingAmount = 4_000_000
        let new = Debt(name: "New", remainingAmount: 1, dueDate: debt.dueDate, dueDay: 11, repeatsMonthly: false, createdAt: debt.createdAt)

        await #expect(throws: (any Error).self) { try await debts.save(paid) }
        #expect(try await debts.all() == [debt])
        await #expect(throws: (any Error).self) { try await debts.save(new) }
        #expect(try await debts.all() == [debt])
        await #expect(throws: (any Error).self) { try await debts.delete(id: debt.id) }
        #expect(try await debts.all() == [debt])
    }

    @Test func storeFromBeforeDebtsOpens() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "outflo-debts-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Outflo.store")
        let wallet = Wallet(
            name: "BCA",
            type: .bank,
            presetKey: "bca",
            colorKey: .blue,
            symbolName: "building.columns.fill",
            openingBalance: 100_000,
            balanceStartDate: Self.referenceDate,
            sourceAppNames: ["myBCA"]
        )
        let transaction = Domain.Transaction(
            amount: 42_000,
            date: Self.referenceDate,
            note: "Indomaret",
            status: .confirmed,
            source: .notification,
            parseResult: .ok,
            rawText: "You spent IDR 42,000.00 at Groceries.",
            createdAt: Self.referenceDate,
            kind: .expense,
            walletID: wallet.id
        )

        do {
            let schema = Schema([TransactionModel.self, CategoryModel.self, CategoryRuleModel.self, WalletModel.self])
            let old = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
            let context = ModelContext(old)
            context.insert(TransactionModel(transaction))
            context.insert(WalletModel(wallet))
            try context.save()
        }

        let schema = Schema([TransactionModel.self, CategoryModel.self, CategoryRuleModel.self, WalletModel.self, DebtModel.self])
        let updated = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])

        #expect(try await SwiftDataTransactionRepository(modelContainer: updated).all() == [transaction])
        #expect(try await SwiftDataWalletRepository(modelContainer: updated).all() == [wallet])
        #expect(try await SwiftDataDebtRepository(modelContainer: updated).all().isEmpty)
    }
}

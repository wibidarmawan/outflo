//
//  SwiftDataMoneyOwedRepositoryTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import SwiftData
import Testing
@testable import Data

@Suite struct SwiftDataMoneyOwedRepositoryTests {
    private static let referenceDate = Date(timeIntervalSince1970: 1_797_000_000)

    private func make(name: String = "Budi", due: Date? = referenceDate) -> MoneyOwed {
        MoneyOwed(name: name, remainingAmount: 500_000, dueDate: due, createdAt: Self.referenceDate.addingTimeInterval(-60))
    }

    @Test(arguments: [referenceDate, nil])
    func moneyOwedRepositoryCRUD(_ due: Date?) async throws {
        let repository = SwiftDataMoneyOwedRepository(modelContainer: try OutfloStore.makeContainer(inMemory: true))
        let other = make(name: "Sari")
        var moneyOwed = make(due: due)
        moneyOwed.remainingAmount = try #require(Decimal(string: "500000.25"))
        try await repository.save(other)

        try await repository.save(moneyOwed)
        #expect(try await repository.moneyOwed(id: moneyOwed.id) == moneyOwed)

        moneyOwed.name = "Budi S."
        moneyOwed.remainingAmount = 0
        moneyOwed.dueDate = due == nil ? Self.referenceDate.addingTimeInterval(86_400) : nil
        try await repository.save(moneyOwed)
        #expect(try await repository.moneyOwed(id: moneyOwed.id) == moneyOwed)
        #expect(try await repository.all().count == 2)

        try await repository.delete(id: UUID())
        #expect(try await repository.all().count == 2)

        try await repository.delete(id: moneyOwed.id)
        #expect(try await repository.all() == [other])
        #expect(try await repository.moneyOwed(id: moneyOwed.id) == nil)
    }

    /// A change left behind by a failed save would be read back by the retry, which would then record the receipt twice.
    @Test func failedSaveLeavesNothingBehind() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "outflo-owed-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Outflo.store")
        let schema = Schema([MoneyOwedModel.self])
        let stored = make()
        let writable = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
        try await SwiftDataMoneyOwedRepository(modelContainer: writable).save(stored)
        let readOnly = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, url: storeURL, allowsSave: false)]
        )
        let repository = SwiftDataMoneyOwedRepository(modelContainer: readOnly)

        await #expect(throws: (any Error).self) { try await repository.save(stored.receiving(200_000)) }
        #expect(try await repository.all() == [stored])
        await #expect(throws: (any Error).self) { try await repository.save(make(name: "New")) }
        #expect(try await repository.all() == [stored])
        await #expect(throws: (any Error).self) { try await repository.delete(id: stored.id) }
        #expect(try await repository.all() == [stored])
    }

    @Test func storeFromBeforeMoneyOwedOpens() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "outflo-owed-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appending(path: "Outflo.store")
        let oldModels: [any PersistentModel.Type] = [
            TransactionModel.self, CategoryModel.self, CategoryRuleModel.self, WalletModel.self, DebtModel.self,
            DebtPaymentModel.self,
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
        let payment = DebtPayment(
            debtID: debt.id,
            amount: 500_000,
            paidAt: Self.referenceDate,
            dueDate: Self.referenceDate.addingTimeInterval(-86_400),
            nextDueDate: Self.referenceDate,
            recordedAt: Self.referenceDate
        )

        do {
            let schema = Schema(oldModels)
            let old = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
            let context = ModelContext(old)
            context.insert(DebtModel(debt))
            context.insert(DebtPaymentModel(payment))
            try context.save()
        }

        let schema = Schema(oldModels + [MoneyOwedModel.self])
        let updated = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: storeURL)])
        let debts = SwiftDataDebtRepository(modelContainer: updated)
        let repository = SwiftDataMoneyOwedRepository(modelContainer: updated)

        #expect(try await debts.all() == [debt])
        #expect(try await debts.payments(debtID: debt.id) == [payment])
        #expect(try await repository.all().isEmpty)
        let moneyOwed = make()
        try await repository.save(moneyOwed)
        #expect(try await repository.all() == [moneyOwed])
    }

    // MARK: - With its transaction

    @Test func saveWritesTransactionAndItemTogether() async throws {
        let container = try OutfloStore.makeContainer(inMemory: true)
        let items = SwiftDataMoneyOwedRepository(modelContainer: container)
        let transactions = SwiftDataTransactionRepository(modelContainer: container)
        let item = make()
        var loan = Self.loan(to: item)

        try await items.save(loan, with: item)
        #expect(try await transactions.all() == [loan])
        #expect(try await items.all() == [item])

        loan.amount = 75_000
        try await items.save(loan, with: item)
        #expect(try await transactions.all() == [loan])
        #expect(try await items.all() == [item])
    }

    private static func loan(to item: MoneyOwed) -> Domain.Transaction {
        Domain.Transaction(
            amount: 50_000, date: referenceDate, status: .confirmed, source: .manual, parseResult: .ok,
            createdAt: referenceDate, kind: .transfer, walletID: UUID(), moneyOwedID: item.id
        )
    }
}

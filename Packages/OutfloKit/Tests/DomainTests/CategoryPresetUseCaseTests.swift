//
//  CategoryPresetUseCaseTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct CategoryPresetUseCaseTests {
    private typealias Fixtures = TransactionFixtures

    private func preset(_ key: String, kind: CategoryKind = .expense) throws -> CategoryPreset {
        try #require(CategoryPresets.all.first { $0.kind == kind && $0.key == key })
    }

    @Test func applyCreatesSelectedAndBothOthers() async throws {
        let categories = FakeCategoryRepository()
        let transactions = FakeTransactionRepository()
        let food = try preset("food")
        let expenseOther = CategoryPresets.other(.expense)
        let incomeOther = CategoryPresets.other(.income)

        try await ApplyCategoryPresets(categories: categories, transactions: transactions)([food])

        let stored = await categories.all()
        #expect(stored.count == 3)
        for expected in [food, expenseOther, incomeOther] {
            let match = try #require(stored.first { $0.matches(expected) })
            #expect(match.origin == .preset)
            #expect(match.name == expected.name)
            #expect(match.colorKey == expected.colorKey)
            #expect(match.symbolName == expected.symbolName)
        }
    }

    @Test func applyIsIdempotent() async throws {
        let categories = FakeCategoryRepository()
        let transactions = FakeTransactionRepository()
        let apply = ApplyCategoryPresets(categories: categories, transactions: transactions)

        try await apply(CategoryPresets.defaultSelection)
        let firstRun = await categories.all()
        try await apply(CategoryPresets.defaultSelection)
        let secondRun = await categories.all()

        #expect(firstRun.count == 8)
        #expect(secondRun.count == 8)
        #expect(Set(firstRun.map(\.id)) == Set(secondRun.map(\.id)))
    }

    @Test func applyAdoptsSameNamedCategory() async throws {
        let bcaGroceries = Domain.Category(
            name: "Groceries",
            origin: .bca,
            colorKey: .green,
            symbolName: "cart.fill"
        )
        let rows = [
            Fixtures.make(amount: 10_000, categoryID: bcaGroceries.id),
            Fixtures.make(amount: 20_000, categoryID: bcaGroceries.id),
            Fixtures.make(amount: 30_000, categoryID: bcaGroceries.id),
        ]
        let categories = FakeCategoryRepository([bcaGroceries])
        let transactions = FakeTransactionRepository(rows)

        try await ApplyCategoryPresets(categories: categories, transactions: transactions)([try preset("groceries")])

        let adopted = try #require(await categories.all().first { $0.presetKey == "groceries" })
        #expect(adopted.id == bcaGroceries.id)
        #expect(adopted.origin == .preset)
        #expect(adopted.colorKey == .green)
        #expect(adopted.symbolName == "cart.fill")
        #expect(await categories.all().filter { $0.isNamed("Groceries") }.count == 1)
        #expect(await transactions.all().allSatisfy { $0.categoryID == bcaGroceries.id })
    }

    @Test func applyMovesMappedBCACategories() async throws {
        let bcaFood = Domain.Category(name: "Food & Beverage", origin: .bca, colorKey: .orange, symbolName: "fork.knife")
        let bcaTransfer = Domain.Category(name: "Account Transfer", origin: .bca, colorKey: .pink, symbolName: "tag.fill")
        let bcaMisc = Domain.Category(name: "Miscellaneous", origin: .bca, colorKey: .teal, symbolName: "tag.fill")
        let foodRows = [
            Fixtures.make(amount: 31_000, categoryID: bcaFood.id),
            Fixtures.make(amount: 45_000, categoryID: bcaFood.id),
        ]
        let transferRow = Fixtures.make(amount: 100_000, categoryID: bcaTransfer.id)
        let miscRow = Fixtures.make(amount: 15_000, categoryID: bcaMisc.id)
        let categories = FakeCategoryRepository([bcaFood, bcaTransfer, bcaMisc])
        let transactions = FakeTransactionRepository(foodRows + [transferRow, miscRow])

        try await ApplyCategoryPresets(categories: categories, transactions: transactions)(CategoryPresets.defaultSelection)

        let storedCategories = await categories.all()
        let food = try #require(storedCategories.first { $0.kind == .expense && $0.presetKey == "food" })
        let expenseOther = try #require(storedCategories.first { $0.kind == .expense && $0.isOther })
        #expect(!storedCategories.contains { $0.origin == .bca })

        let storedTransactions = await transactions.all()
        for row in foodRows {
            #expect(storedTransactions.first { $0.id == row.id }?.categoryID == food.id)
        }
        #expect(storedTransactions.first { $0.id == transferRow.id }?.categoryID == expenseOther.id)
        #expect(storedTransactions.first { $0.id == miscRow.id }?.categoryID == expenseOther.id)
    }

    @Test func applyKeepsUnselectedBCACategoryAsUser() async throws {
        let business = Domain.Category(name: "Business Expense", origin: .bca, colorKey: .purple, symbolName: "briefcase.fill")
        let row = Fixtures.make(amount: 250_000, categoryID: business.id)
        let categories = FakeCategoryRepository([business])
        let transactions = FakeTransactionRepository([row])

        try await ApplyCategoryPresets(categories: categories, transactions: transactions)(CategoryPresets.defaultSelection)

        let kept = try #require(await categories.all().first { $0.id == business.id })
        #expect(kept.origin == .user)
        #expect(kept.name == "Business Expense")
        #expect(kept.colorKey == .purple)
        #expect(kept.symbolName == "briefcase.fill")
        #expect(await transactions.all().first?.categoryID == business.id)
    }

    @Test func applyLeavesOwnCategoriesAlone() async throws {
        let kopi = Domain.Category(name: "Kopi", origin: .user, colorKey: .pink, symbolName: CategoryCatalog.defaultSymbolName)
        let row = Fixtures.make(amount: 28_000, categoryID: kopi.id)
        let categories = FakeCategoryRepository([kopi])
        let transactions = FakeTransactionRepository([row])

        try await ApplyCategoryPresets(categories: categories, transactions: transactions)(CategoryPresets.defaultSelection)

        #expect(await categories.all().contains(kopi))
        #expect(await transactions.all().first?.categoryID == kopi.id)
    }

    @Test func rerunDeletesEmptiedBCACategory() async throws {
        let presets = Fixtures.presetCategories(CategoryPresets.defaultSelection)
        let leftoverBCA = Domain.Category(name: "Food & Beverage", origin: .bca, colorKey: .orange, symbolName: "fork.knife")
        let categories = FakeCategoryRepository(presets + [leftoverBCA])
        let transactions = FakeTransactionRepository()

        try await ApplyCategoryPresets(categories: categories, transactions: transactions)(CategoryPresets.defaultSelection)

        #expect(!(await categories.all().contains { $0.id == leftoverBCA.id }))
        #expect(await categories.all().count == presets.count)
    }

    @Test func presetMigrationKeepsMonthTotals() async throws {
        let bcaFood = Domain.Category(name: "Food & Beverage", origin: .bca, colorKey: .orange, symbolName: "fork.knife")
        let bcaGroceries = Domain.Category(name: "Groceries", origin: .bca, colorKey: .green, symbolName: "cart.fill")
        let bcaTransport = Domain.Category(name: "Transportation", origin: .bca, colorKey: .blue, symbolName: "car.fill")
        let bcaUtilities = Domain.Category(name: "Utilities", origin: .bca, colorKey: .yellow, symbolName: "bolt.fill")
        let bcaBusiness = Domain.Category(name: "Business Expense", origin: .bca, colorKey: .purple, symbolName: "briefcase.fill")

        let monthDate = Fixtures.jakarta(2026, 12, 10)
        let rows = [
            Fixtures.make(amount: 31_000, date: monthDate, categoryID: bcaFood.id, status: .pending, parseResult: .ok),
            Fixtures.make(amount: 45_000, date: monthDate, categoryID: bcaGroceries.id, status: .confirmed, parseResult: .ok),
            Fixtures.make(amount: 50_000, date: monthDate, categoryID: bcaTransport.id, status: .pending, parseResult: .ok),
            Fixtures.make(amount: 120_000, date: monthDate, categoryID: bcaUtilities.id, status: .confirmed, parseResult: .ok),
            Fixtures.make(amount: 200_000, date: monthDate, categoryID: bcaBusiness.id, status: .pending, parseResult: .ok),
            Fixtures.make(amount: nil, date: monthDate, categoryID: nil, status: .pending, parseResult: .unrecognized, kind: nil),
            Fixtures.make(amount: 11_000_000, date: monthDate, categoryID: nil, status: .pending, parseResult: .ok, kind: .income),
        ]
        let categories = FakeCategoryRepository([bcaFood, bcaGroceries, bcaTransport, bcaUtilities, bcaBusiness])
        let transactions = FakeTransactionRepository(rows)
        let summary = GetMonthlySummary(
            transactions: transactions,
            categories: categories,
            calendar: Fixtures.jakartaCalendar,
            now: { Fixtures.jakarta(2026, 12, 21) }
        )

        let before = try await summary(monthContaining: monthDate, kind: .expense)
        let nilCategoryCountBefore = await transactions.all().filter { $0.categoryID == nil }.count

        try await ApplyCategoryPresets(categories: categories, transactions: transactions)(CategoryPresets.defaultSelection)

        let after = try await summary(monthContaining: monthDate, kind: .expense)
        let nilCategoryCountAfter = await transactions.all().filter { $0.categoryID == nil }.count

        #expect(after.expenseTotal == before.expenseTotal)
        #expect(after.incomeTotal == before.incomeTotal)
        #expect(nilCategoryCountAfter == nilCategoryCountBefore)
    }
}

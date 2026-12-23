//
//  CategoryUseCaseTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct CategoryUseCaseTests {
    private typealias Fixtures = TransactionFixtures

    @Test func addCategoryRejectsDuplicateNameIgnoringCase() async throws {
        let repository = FakeCategoryRepository()
        let addCategory = AddCategory(categories: repository)

        let hobby = try await addCategory(name: "Hobby", kind: .expense)
        #expect(hobby.origin == .user)
        #expect(hobby.colorKey == CategoryCatalog.rotation[0])
        #expect(hobby.symbolName == CategoryCatalog.defaultSymbolName)

        await #expect(throws: DomainError.duplicateCategoryName) {
            try await addCategory(name: "hOBBY", kind: .expense)
        }
        #expect(try await GetCategories(categories: repository)().map(\.name) == ["Hobby"])
    }

    @Test func categoryNamesUniquePerKind() async throws {
        let repository = FakeCategoryRepository()
        let addCategory = AddCategory(categories: repository)

        let expenseOther = try await addCategory(name: "Lainnya", kind: .expense)
        let incomeOther = try await addCategory(name: "Lainnya", kind: .income)

        #expect(expenseOther.kind == .expense)
        #expect(incomeOther.kind == .income)
        await #expect(throws: DomainError.duplicateCategoryName) {
            try await addCategory(name: "lainnya", kind: .expense)
        }
        #expect(await repository.all().count == 2)
    }

    // MARK: - Delete

    @Test func deleteCategoryUncategorizesTransactions() async throws {
        let hobby = Domain.Category(name: "Hobby", origin: .user, colorKey: .pink, symbolName: CategoryCatalog.defaultSymbolName)
        let otherID = UUID()
        let inHobby = [Fixtures.make(categoryID: hobby.id), Fixtures.make(categoryID: hobby.id)]
        let elsewhere = Fixtures.make(categoryID: otherID)
        let categories = FakeCategoryRepository([hobby])
        let transactions = FakeTransactionRepository(inHobby + [elsewhere])

        try await DeleteCategory(categories: categories, transactions: transactions, rules: FakeCategoryRuleRepository())(id: hobby.id)

        #expect(await categories.all().isEmpty)
        let stored = await transactions.all()
        #expect(stored.count == 3)
        #expect(stored.filter { inHobby.map(\.id).contains($0.id) }.allSatisfy { $0.categoryID == nil })
        #expect(stored.first { $0.id == elsewhere.id }?.categoryID == otherID)
        // One bulk write, not one save per transaction (each save reloads every screen).
        #expect(await transactions.saveCount == 0)
    }

    @Test func deletePresetCategoryRemovesItsRules() async throws {
        let shopping = Domain.Category(
            name: "Shopping",
            origin: .preset,
            colorKey: .pink,
            symbolName: "bag.fill",
            kind: .expense,
            presetKey: "shopping"
        )
        let otherCategoryID = UUID()
        let shoppingRule = CategoryRule(label: "Tokopedia", kind: .expense, categoryID: shopping.id)
        let otherRule = CategoryRule(label: "Kopi", kind: .expense, categoryID: otherCategoryID)
        let row = Fixtures.make(categoryID: shopping.id)

        let categories = FakeCategoryRepository([shopping])
        let transactions = FakeTransactionRepository([row])
        let rules = FakeCategoryRuleRepository([shoppingRule, otherRule])

        try await DeleteCategory(categories: categories, transactions: transactions, rules: rules)(id: shopping.id)

        #expect(await categories.all().isEmpty)
        #expect(await transactions.all().first?.categoryID == nil)
        #expect(await rules.all() == [otherRule])
    }

    @Test func cannotDeleteOther() async throws {
        let expenseOther = Domain.Category(
            name: "Other",
            origin: .preset,
            colorKey: .indigo,
            symbolName: "square.grid.2x2.fill",
            kind: .expense,
            presetKey: CategoryPresets.otherKey
        )
        let categories = FakeCategoryRepository([expenseOther])
        let deleteCategory = DeleteCategory(
            categories: categories,
            transactions: FakeTransactionRepository(),
            rules: FakeCategoryRuleRepository()
        )

        await #expect(throws: DomainError.cannotDeleteOtherCategory) {
            try await deleteCategory(id: expenseOther.id)
        }
        #expect(await categories.all() == [expenseOther])
    }

    @Test func deleteCategoryRejectsBCA() async throws {
        let groceries = Domain.Category(name: "Groceries", origin: .bca, colorKey: .green, symbolName: "cart.fill")
        let categories = FakeCategoryRepository([groceries])
        let deleteCategory = DeleteCategory(
            categories: categories,
            transactions: FakeTransactionRepository(),
            rules: FakeCategoryRuleRepository()
        )

        await #expect(throws: DomainError.cannotDeleteBCACategory) {
            try await deleteCategory(id: groceries.id)
        }
        #expect(await categories.all() == [groceries])
    }

    @Test func deleteCategoryNotFound() async throws {
        let deleteCategory = DeleteCategory(
            categories: FakeCategoryRepository(),
            transactions: FakeTransactionRepository(),
            rules: FakeCategoryRuleRepository()
        )

        await #expect(throws: DomainError.notFound) {
            try await deleteCategory(id: UUID())
        }
    }

    @Test func countCategoryTransactions() async throws {
        let categoryID = UUID()
        let transactions = FakeTransactionRepository(
            [Fixtures.make(categoryID: categoryID), Fixtures.make(categoryID: categoryID), Fixtures.make(categoryID: UUID())]
        )

        #expect(try await CountCategoryTransactions(transactions: transactions)(categoryID: categoryID) == 2)
    }
}

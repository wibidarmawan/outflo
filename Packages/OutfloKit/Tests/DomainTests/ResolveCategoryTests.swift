//
//  ResolveCategoryTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct ResolveCategoryTests {
    private func defaultCategories() -> [Domain.Category] {
        TransactionFixtures.presetCategories(CategoryPresets.defaultSelection)
    }

    @Test func learnedRuleWinsOverTable() async throws {
        let presets = defaultCategories()
        let dapur = Domain.Category(
            name: "Dapur",
            origin: .user,
            colorKey: .pink,
            symbolName: CategoryCatalog.defaultSymbolName,
            kind: .expense
        )
        let categories = FakeCategoryRepository(presets + [dapur])
        let rules = FakeCategoryRuleRepository([
            CategoryRule(label: "Groceries", kind: .expense, categoryID: dapur.id),
        ])

        let resolved = try await ResolveCategory(categories: categories, rules: rules)(
            label: "Groceries",
            kind: .expense
        )

        #expect(resolved == .category(id: dapur.id, guessed: false))
    }

    @Test func tableUsesSelectedPreset() async throws {
        let presets = defaultCategories()
        let food = try #require(presets.first { $0.kind == .expense && $0.presetKey == "food" })
        let categories = FakeCategoryRepository(presets)
        let rules = FakeCategoryRuleRepository()

        let resolved = try await ResolveCategory(categories: categories, rules: rules)(
            label: "Food & Beverage",
            kind: .expense
        )

        #expect(resolved == .category(id: food.id, guessed: false))
    }

    @Test func tableSkipsUnselectedPreset() async throws {
        let presets = defaultCategories()
        let expenseOther = try #require(presets.first { $0.kind == .expense && $0.isOther })
        let categories = FakeCategoryRepository(presets)
        let rules = FakeCategoryRuleRepository()

        let resolved = try await ResolveCategory(categories: categories, rules: rules)(
            label: "Business Expense",
            kind: .expense
        )

        #expect(resolved == .category(id: expenseOther.id, guessed: true))
    }

    @Test func unknownLabelFallsToOtherOfKind() async throws {
        let presets = defaultCategories()
        let incomeOther = try #require(presets.first { $0.kind == .income && $0.isOther })
        let categories = FakeCategoryRepository(presets)
        let rules = FakeCategoryRuleRepository()

        let resolved = try await ResolveCategory(categories: categories, rules: rules)(
            label: "PT MAJU BERSAMA",
            kind: .income
        )

        #expect(resolved == .category(id: incomeOther.id, guessed: true))
    }

    @Test func ruleOfOtherKindIsIgnored() async throws {
        let presets = defaultCategories()
        let groceries = try #require(presets.first { $0.kind == .expense && $0.presetKey == "groceries" })
        let salary = try #require(presets.first { $0.kind == .income && $0.presetKey == "salary" })
        let categories = FakeCategoryRepository(presets)
        let rules = FakeCategoryRuleRepository([
            CategoryRule(label: "Groceries", kind: .income, categoryID: salary.id),
        ])

        let resolved = try await ResolveCategory(categories: categories, rules: rules)(
            label: "Groceries",
            kind: .expense
        )

        #expect(resolved == .category(id: groceries.id, guessed: false))
    }

    @Test func ruleToMissingCategoryIsIgnored() async throws {
        let presets = defaultCategories()
        let groceries = try #require(presets.first { $0.kind == .expense && $0.presetKey == "groceries" })
        let categories = FakeCategoryRepository(presets)
        let rules = FakeCategoryRuleRepository([
            CategoryRule(label: "Groceries", kind: .expense, categoryID: UUID()),
        ])

        let resolved = try await ResolveCategory(categories: categories, rules: rules)(
            label: "Groceries",
            kind: .expense
        )

        #expect(resolved == .category(id: groceries.id, guessed: false))
    }

    @Test func noOtherMeansPresetsNotApplied() async throws {
        let food = Domain.Category(
            name: "Food & Drinks",
            origin: .preset,
            colorKey: .orange,
            symbolName: "fork.knife",
            kind: .expense,
            presetKey: "food"
        )
        let categories = FakeCategoryRepository([food])
        let rules = FakeCategoryRuleRepository()

        let resolved = try await ResolveCategory(categories: categories, rules: rules)(
            label: "Food & Beverage",
            kind: .expense
        )

        #expect(resolved == .presetsNotApplied)
    }

    @Test func incomeUsesSourceCategoryTable() async throws {
        let presets = defaultCategories()
        let incomingTransfer = try #require(presets.first { $0.kind == .income && $0.presetKey == "incomingTransfer" })
        let incomeOther = try #require(presets.first { $0.kind == .income && $0.isOther })
        let categories = FakeCategoryRepository([incomingTransfer, incomeOther])
        let rules = FakeCategoryRuleRepository()

        let resolved = try await ResolveCategory(categories: categories, rules: rules)(
            label: "CHRI***NE ANAS**SY",
            kind: .income,
            sourceCategory: "Account Transfer"
        )

        #expect(resolved == .category(id: incomingTransfer.id, guessed: false))
    }

    @Test func incomeTableNeedsTheChosenPreset() async throws {
        let presets = defaultCategories()
        let incomeOther = try #require(presets.first { $0.kind == .income && $0.isOther })
        let categories = FakeCategoryRepository([incomeOther])
        let rules = FakeCategoryRuleRepository()

        let resolved = try await ResolveCategory(categories: categories, rules: rules)(
            label: "CHRI***NE ANAS**SY",
            kind: .income,
            sourceCategory: "Account Transfer"
        )

        #expect(resolved == .category(id: incomeOther.id, guessed: true))
    }
}

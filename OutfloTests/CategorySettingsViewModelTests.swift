//
//  CategorySettingsViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Data
import Domain
import Foundation
import SwiftData
import Testing
@testable import Outflo

@MainActor
@Suite struct CategorySettingsViewModelTests {
    // MARK: - Fixtures

    private let store: ModelContainer
    private let defaults: UserDefaults
    private let container: AppContainer

    init() throws {
        store = try OutfloStore.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(store: store, defaults: defaults)
    }

    private func makeViewModel(language: AppLanguage = .english) -> CategorySettingsViewModel {
        container.makeCategorySettingsViewModel(language: language)
    }

    // MARK: - Tests

    @Test func listsCategoriesOfChosenKindOtherLast() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let viewModel = makeViewModel(language: .indonesian)
        await viewModel.load()

        let expenseNames = viewModel.categories.map { CategoryDisplayName.name(for: $0, language: .indonesian) }
        #expect(expenseNames.last == "Lainnya")
        #expect(expenseNames.dropLast() == expenseNames.dropLast().sorted { $0.localizedStandardCompare($1) == .orderedAscending })
        #expect(viewModel.categories.allSatisfy { $0.kind == .expense })

        viewModel.kind = .income
        let incomeNames = viewModel.categories.map { CategoryDisplayName.name(for: $0, language: .indonesian) }
        #expect(incomeNames == ["Gaji", "Transfer Masuk", "Lainnya"])
    }

    @Test func recommendationsExcludeStoredPresets() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let viewModel = makeViewModel()
        await viewModel.load()

        #expect(viewModel.recommendations.count == 7)
        let health = try #require(viewModel.recommendations.first { $0.key == "health" })

        try await viewModel.addPreset(health)

        #expect(viewModel.recommendations.count == 6)
        #expect(!viewModel.recommendations.contains(health))
        #expect(viewModel.categories.contains { $0.matches(health) })
    }

    @Test func otherIsNotDeletable() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let viewModel = makeViewModel()
        await viewModel.load()

        let other = try #require(viewModel.categories.first { $0.isOther })
        let food = try #require(viewModel.categories.first { $0.presetKey == "food" })
        #expect(!viewModel.canDelete(other))
        #expect(viewModel.canDelete(food))
    }

    @Test func deletingCategoryRemovesItsMapping() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let stored = try await container.getCategories()
        let food = try #require(stored.first { $0.kind == .expense && $0.presetKey == "food" })
        _ = try await container.rememberCategoryRule(CategoryRuleSuggestion(label: "Kopi", kind: .expense, categoryID: food.id))

        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.rules.count == 1)

        try await viewModel.delete(food)

        #expect(viewModel.rules.isEmpty)
        #expect(try await container.getCategoryRules().isEmpty)
    }

    @Test func changingRuleCategoryKeepsOneRule() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let stored = try await container.getCategories()
        let food = try #require(stored.first { $0.kind == .expense && $0.presetKey == "food" })
        let groceries = try #require(stored.first { $0.kind == .expense && $0.presetKey == "groceries" })
        _ = try await container.rememberCategoryRule(CategoryRuleSuggestion(label: "Minimarket", kind: .expense, categoryID: food.id))

        let viewModel = makeViewModel()
        await viewModel.load()
        let rule = try #require(viewModel.rules.first?.rule)

        try await viewModel.changeRule(rule, to: groceries)

        let rules = try await container.getCategoryRules()
        #expect(rules.count == 1)
        #expect(rules.first?.id == rule.id)
        #expect(rules.first?.categoryID == groceries.id)
        #expect(viewModel.rules.first?.category?.id == groceries.id)
    }

    @Test func rulesListShowsOnlyChosenKind() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let stored = try await container.getCategories()
        let food = try #require(stored.first { $0.kind == .expense && $0.presetKey == "food" })
        let salary = try #require(stored.first { $0.kind == .income && $0.presetKey == "salary" })
        _ = try await container.rememberCategoryRule(CategoryRuleSuggestion(label: "Warung", kind: .expense, categoryID: food.id))
        _ = try await container.rememberCategoryRule(CategoryRuleSuggestion(label: "PT MAJU", kind: .income, categoryID: salary.id))

        let viewModel = makeViewModel()
        await viewModel.load()

        #expect(viewModel.rules.map(\.rule.label) == ["Warung"])
        viewModel.kind = .income
        #expect(viewModel.rules.map(\.rule.label) == ["PT MAJU"])
    }
}

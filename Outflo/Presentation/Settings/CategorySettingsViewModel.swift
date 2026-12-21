//
//  CategorySettingsViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for Settings → Categories: manage categories per kind, add unused presets, and edit or delete learned rules.
@Observable
@MainActor
final class CategorySettingsViewModel {
    // MARK: - Types

    /// A learned rule paired with its resolved target category for display.
    struct RuleRow: Identifiable, Equatable {
        let rule: CategoryRule
        let category: Domain.Category?

        var id: UUID { rule.id }
    }

    // MARK: - State

    /// Which kind of categories and rules is currently displayed.
    var kind: CategoryKind = .expense
    private var allCategories: [Domain.Category] = []
    private var allRules: [CategoryRule] = []

    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let addCategoryUseCase: AddCategory
    @ObservationIgnored private let deleteCategoryUseCase: DeleteCategory
    @ObservationIgnored private let countCategoryTransactions: CountCategoryTransactions
    @ObservationIgnored private let applyCategoryPresets: ApplyCategoryPresets
    @ObservationIgnored private let getCategoryRules: GetCategoryRules
    @ObservationIgnored private let rememberCategoryRule: RememberCategoryRule
    @ObservationIgnored private let deleteCategoryRule: DeleteCategoryRule
    @ObservationIgnored private let changes: StoreChangeSignal
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "CategorySettingsViewModel")

    // MARK: - Init

    /// Creates the view model.
    init(
        language: AppLanguage,
        getCategories: GetCategories,
        addCategory: AddCategory,
        deleteCategory: DeleteCategory,
        countCategoryTransactions: CountCategoryTransactions,
        applyCategoryPresets: ApplyCategoryPresets,
        getCategoryRules: GetCategoryRules,
        rememberCategoryRule: RememberCategoryRule,
        deleteCategoryRule: DeleteCategoryRule,
        changes: StoreChangeSignal
    ) {
        self.language = language
        self.getCategories = getCategories
        addCategoryUseCase = addCategory
        deleteCategoryUseCase = deleteCategory
        self.countCategoryTransactions = countCategoryTransactions
        self.applyCategoryPresets = applyCategoryPresets
        self.getCategoryRules = getCategoryRules
        self.rememberCategoryRule = rememberCategoryRule
        self.deleteCategoryRule = deleteCategoryRule
        self.changes = changes
    }

    // MARK: - Derived

    /// Stored categories of the selected `kind`, sorted by localized display name with Other last.
    var categories: [Domain.Category] {
        CategoryDisplayName.sorted(allCategories.filter { $0.kind == kind }, language: language)
    }

    /// Built-in presets of the selected `kind` that are not yet stored.
    var recommendations: [CategoryPreset] {
        let storedOfKind = allCategories.filter { $0.kind == kind }
        return CategoryPresets.presets(of: kind).filter { preset in
            !storedOfKind.contains { $0.matches(preset) }
        }
    }

    /// Learned rules of the selected `kind`, each paired with its target category.
    var rules: [RuleRow] {
        let categoriesByID = Dictionary(uniqueKeysWithValues: allCategories.map { ($0.id, $0) })
        return allRules
            .filter { $0.kind == kind }
            .map { RuleRow(rule: $0, category: categoriesByID[$0.categoryID]) }
    }

    /// Whether `category` can be deleted by the owner.
    func canDelete(_ category: Domain.Category) -> Bool {
        category.canBeDeleted
    }

    // MARK: - Actions

    /// Loads categories and learned rules from the store.
    func load() async {
        do {
            allCategories = try await getCategories()
        } catch {
            Self.logger.error("Categories failed: \(error.localizedDescription, privacy: .public)")
        }
        do {
            allRules = try await getCategoryRules()
        } catch {
            Self.logger.error("Rules failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Reloads whenever the SwiftData store saves.
    func observeStoreChanges() async {
        for await _ in changes.changes() {
            await load()
        }
    }

    /// Creates a new owner category of the selected `kind`.
    func addCategory(named name: String) async throws {
        _ = try await addCategoryUseCase(name: name, kind: kind)
        await load()
    }

    /// Adds a recommended preset category via `ApplyCategoryPresets`.
    func addPreset(_ preset: CategoryPreset) async throws {
        try await applyCategoryPresets([preset])
        await load()
    }

    /// Counts transactions using `category` for the delete confirmation alert; 0 on failure.
    func transactionCount(for category: Domain.Category) async -> Int {
        do {
            return try await countCategoryTransactions(categoryID: category.id)
        } catch {
            Self.logger.error("Count failed: \(error.localizedDescription, privacy: .public)")
            return 0
        }
    }

    /// Deletes `category`, uncategorizing its transactions and removing rules pointing at it.
    func delete(_ category: Domain.Category) async throws {
        try await deleteCategoryUseCase(id: category.id)
        await load()
    }

    /// Updates `rule` to map its label to `category`.
    func changeRule(_ rule: CategoryRule, to category: Domain.Category) async throws {
        let suggestion = CategoryRuleSuggestion(label: rule.label, kind: rule.kind, categoryID: category.id)
        _ = try await rememberCategoryRule(suggestion)
        await load()
    }

    /// Deletes `rule`.
    func deleteRule(_ rule: CategoryRule) async throws {
        try await deleteCategoryRule(id: rule.id)
        await load()
    }
}

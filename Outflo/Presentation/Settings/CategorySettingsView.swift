//
//  CategorySettingsView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import SwiftUI

/// Settings → Categories: manage categories per kind, add unused presets, and edit or delete learned rules.
struct CategorySettingsView: View {
    // MARK: - Properties

    @State private var viewModel: CategorySettingsViewModel
    @State private var isAddingCategory = false
    @State private var newCategoryName = ""
    @State private var pendingDeletion: PendingCategoryDeletion?
    @State private var failureKey: LocalizedStringKey?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the screen.
    init(viewModel: CategorySettingsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - Body

    var body: some View {
        List {
            kindSection
            Group {
                categoriesSection
                recommendedSection
                rulesSection
            }
            .surfaceRows()
        }
        .listStyle(.insetGrouped)
        .groundBackground()
        .navigationTitle(Text("settings.categories"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.load()
            await viewModel.observeStoreChanges()
        }
        .alert("form.category.add", isPresented: $isAddingCategory) {
            TextField("form.category.name", text: $newCategoryName)
                .textInputAutocapitalization(.words)
            Button("form.cancel", role: .cancel) {}
            Button("form.add") {
                Task { await createCategory() }
            }
            .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .alert(deletionTitle, isPresented: isConfirmingDeletion, presenting: pendingDeletion) { deletion in
            Button("form.category.delete", role: .destructive) {
                Task { await delete(deletion.category) }
            }
            Button("form.cancel", role: .cancel) {}
        } message: { deletion in
            if deletion.transactionCount > 0 {
                Text("form.category.delete.message \(deletion.transactionCount)")
            }
        }
        .alert(failureKey ?? "form.error.save", isPresented: isShowingFailure) {
            Button("form.ok", role: .cancel) {}
        }
    }

    // MARK: - Sections

    private var kindSection: some View {
        Section {
            Picker(selection: $viewModel.kind) {
                Text("summary.kind.expense").tag(CategoryKind.expense)
                Text("summary.kind.income").tag(CategoryKind.income)
            } label: {
                EmptyView()
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    private var categoriesSection: some View {
        Section {
            ForEach(viewModel.categories) { category in
                HStack(spacing: 12) {
                    CategoryIcon(category: category)
                        .accessibilityHidden(true)
                    Text(CategoryDisplayName.name(for: category, language: language))
                        .foregroundStyle(Color(.ink))
                }
                .swipeActions(edge: .trailing) {
                    if viewModel.canDelete(category) {
                        Button("form.category.delete", systemImage: "trash") {
                            Task { await askToDelete(category) }
                        }
                        .tint(.red)
                    }
                }
            }

            Button("form.category.add", systemImage: "plus") {
                newCategoryName = ""
                isAddingCategory = true
            }
        } footer: {
            Text("categories.other.footer")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    @ViewBuilder
    private var recommendedSection: some View {
        if !viewModel.recommendations.isEmpty {
            Section {
                ForEach(viewModel.recommendations, id: \.self) { preset in
                    let name = CategoryDisplayName.name(forPreset: preset, language: language)
                    Button {
                        Task { await addPreset(preset) }
                    } label: {
                        HStack(spacing: 12) {
                            CategoryIcon(colorKey: preset.colorKey, symbolName: preset.symbolName)
                            Text(verbatim: name)
                                // `Color(.ink)`: a plain `.primary` would take the button's accent tint.
                                .foregroundStyle(Color(.ink))
                            Spacer(minLength: 8)
                            Image(systemName: "plus.circle")
                                .foregroundStyle(.primary)
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityLabel(Text("categories.preset.add \(name)"))
                }
            } header: {
                Text("categories.section.recommended")
                    .foregroundStyle(Color(.inkSecondary))
            }
        }
    }

    private var rulesSection: some View {
        Section {
            if viewModel.rules.isEmpty {
                Text("categories.rules.empty")
                    .foregroundStyle(Color(.inkSecondary))
            } else {
                ForEach(viewModel.rules) { row in
                    NavigationLink {
                        RuleCategoryPickerView(
                            rule: row.rule,
                            categories: viewModel.categories,
                            onSelect: { category in
                                await changeRule(row.rule, to: category)
                            }
                        )
                    } label: {
                        ruleRowLabel(row)
                    }
                    .swipeActions(edge: .trailing) {
                        Button("form.category.delete", systemImage: "trash") {
                            Task { await deleteRule(row.rule) }
                        }
                        .tint(.red)
                    }
                }
            }
        } header: {
            Text("categories.section.rules")
                .foregroundStyle(Color(.inkSecondary))
        } footer: {
            if !viewModel.rules.isEmpty {
                Text("categories.rules.footer")
                    .foregroundStyle(Color(.inkSecondary))
            }
        }
    }

    // MARK: - Subviews

    /// The label and its category, stacked when they don't fit on one line, so neither name is cut.
    private func ruleRowLabel(_ row: CategorySettingsViewModel.RuleRow) -> some View {
        let label = Text(verbatim: row.rule.label)
            .foregroundStyle(Color(.ink))
        let target = HStack(spacing: 6) {
            CategoryIcon(category: row.category, size: 22)
                .accessibilityHidden(true)
            Text(CategoryDisplayName.name(for: row.category, language: language))
                .foregroundStyle(Color(.inkSecondary))
        }
        let stacked = VStack(alignment: .leading, spacing: 6) {
            label
            target
        }
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        label
                            .fixedSize()
                        Spacer(minLength: 8)
                        target
                            .fixedSize()
                    }
                    stacked
                }
            }
        }
    }

    // MARK: - Actions

    private func createCategory() async {
        do {
            try await viewModel.addCategory(named: newCategoryName)
        } catch DomainError.duplicateCategoryName {
            failureKey = "form.category.duplicate"
        } catch {
            failureKey = "form.error.save"
        }
    }

    private func addPreset(_ preset: CategoryPreset) async {
        do {
            try await viewModel.addPreset(preset)
        } catch {
            failureKey = "form.error.save"
        }
    }

    private func askToDelete(_ category: Domain.Category) async {
        let count = await viewModel.transactionCount(for: category)
        pendingDeletion = PendingCategoryDeletion(category: category, transactionCount: count)
    }

    private func delete(_ category: Domain.Category) async {
        do {
            try await viewModel.delete(category)
        } catch {
            failureKey = "form.error.save"
        }
    }

    private func changeRule(_ rule: CategoryRule, to category: Domain.Category) async {
        do {
            try await viewModel.changeRule(rule, to: category)
        } catch {
            failureKey = "form.error.save"
        }
    }

    private func deleteRule(_ rule: CategoryRule) async {
        do {
            try await viewModel.deleteRule(rule)
        } catch {
            failureKey = "form.error.save"
        }
    }

    // MARK: - Helpers

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }

    private var deletionTitle: Text {
        let name = pendingDeletion.map { CategoryDisplayName.name(for: $0.category, language: language) } ?? ""
        return Text("form.category.delete.title \(name)")
    }

    private var isConfirmingDeletion: Binding<Bool> {
        Binding(
            get: { pendingDeletion != nil },
            set: { isShowing in
                if !isShowing {
                    pendingDeletion = nil
                }
            }
        )
    }

    private var isShowingFailure: Binding<Bool> {
        Binding(
            get: { failureKey != nil },
            set: { isShowing in
                if !isShowing {
                    failureKey = nil
                }
            }
        )
    }
}

// MARK: - Rule target picker

/// Picks the target category for a learned label rule.
private struct RuleCategoryPickerView: View {
    let rule: CategoryRule
    let categories: [Domain.Category]
    let onSelect: (Domain.Category) async -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            ForEach(categories) { category in
                Button {
                    Task {
                        await onSelect(category)
                        dismiss()
                    }
                } label: {
                    HStack(spacing: 12) {
                        CategoryIcon(category: category)
                            .accessibilityHidden(true)
                        Text(CategoryDisplayName.name(for: category, language: AppLanguage(locale: locale)))
                            // `Color(.ink)`: a plain `.primary` would take the button's accent tint.
                            .foregroundStyle(Color(.ink))
                        Spacer()
                        if category.id == rule.categoryID {
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .accessibilityAddTraits(category.id == rule.categoryID ? .isSelected : [])
            }
            .surfaceRows()
        }
        .listStyle(.insetGrouped)
        .groundBackground()
        .navigationTitle(rule.label)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Pending deletion

private struct PendingCategoryDeletion {
    let category: Domain.Category
    let transactionCount: Int
}

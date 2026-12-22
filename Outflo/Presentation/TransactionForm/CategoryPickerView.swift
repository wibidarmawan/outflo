//
//  CategoryPickerView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The category list the form pushes: icon, name and a checkmark, "Add Category", and swipe-to-delete for the owner's own.
struct CategoryPickerView: View {
    // MARK: - Properties

    let viewModel: TransactionFormViewModel
    @State private var isAddingCategory = false
    @State private var newCategoryName = ""
    @State private var failureKey: LocalizedStringKey?
    @State private var pendingDeletion: PendingDeletion?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        List {
            Group {
                Section {
                    ForEach(viewModel.visibleCategories) { category in
                        categoryRow(category)
                            .swipeActions(edge: .trailing) {
                                if viewModel.canDelete(category) {
                                    // Not role .destructive: that role hides the row before the owner answers the dialog.
                                    Button("form.category.delete", systemImage: "trash") {
                                        Task { await askToDelete(category) }
                                    }
                                    .tint(.red)
                                }
                            }
                    }
                }
                Section {
                    Button("form.category.add", systemImage: "plus") {
                        newCategoryName = ""
                        isAddingCategory = true
                    }
                }
            }
            .surfaceRows()
        }
        .listStyle(.insetGrouped)
        .groundBackground()
        .navigationTitle(Text("form.category"))
        .navigationBarTitleDisplayMode(.inline)
        .alert("form.category.add", isPresented: $isAddingCategory) {
            TextField("form.category.name", text: $newCategoryName)
                .textInputAutocapitalization(.words)
            Button("form.cancel", role: .cancel) {}
            Button("form.add") {
                Task { await createCategory() }
            }
            .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        // `presenting:` hands the action the swiped category, even if dismissing clears `pendingDeletion` first.
        // An alert, not a confirmation dialog: since iOS 26 a dialog is a popover anchored to the whole List.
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

    // MARK: - Subviews

    private func categoryRow(_ category: Domain.Category) -> some View {
        Button {
            viewModel.pick(category)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                CategoryIcon(category: category)
                    .accessibilityHidden(true)
                Text(CategoryDisplayName.name(for: category, language: AppLanguage(locale: locale)))
                    // `Color.primary`: a plain `.primary` would take the button's accent tint.
                    .foregroundStyle(Color.primary)
                Spacer()
                if category.id == viewModel.category?.id {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityAddTraits(category.id == viewModel.category?.id ? .isSelected : [])
    }

    // MARK: - Actions

    private func createCategory() async {
        do {
            try await viewModel.createCategory(named: newCategoryName)
            dismiss()
        } catch DomainError.duplicateCategoryName {
            failureKey = "form.category.duplicate"
        } catch {
            failureKey = "form.error.save"
        }
    }

    private func askToDelete(_ category: Domain.Category) async {
        let count = await viewModel.transactionCount(for: category)
        pendingDeletion = PendingDeletion(category: category, transactionCount: count)
    }

    private func delete(_ category: Domain.Category) async {
        do {
            try await viewModel.deleteCategory(category)
        } catch {
            failureKey = "form.error.save"
        }
    }

    // MARK: - Text

    private var deletionTitle: Text {
        let name = pendingDeletion.map { CategoryDisplayName.name(for: $0.category, language: AppLanguage(locale: locale)) } ?? ""
        return Text("form.category.delete.title \(name)")
    }

    // MARK: - Bindings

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

// MARK: - Pending deletion

/// The category the owner swiped, with how many transactions will become uncategorized.
private struct PendingDeletion {
    let category: Domain.Category
    let transactionCount: Int
}

//
//  FixedAssetFormView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// The sheet that adds or edits a fixed asset; an existing one can also be deleted here.
struct FixedAssetFormView: View {
    // MARK: - Properties

    @State private var viewModel: FixedAssetFormViewModel
    @State private var isConfirmingDeletion = false
    @State private var hasFailed = false
    /// The caret in the purchase price, so grouping can keep it between the same digits.
    @State private var purchasePriceSelection: TextSelection?
    @FocusState private var isValueFocused: Bool
    @FocusState private var isNameFocused: Bool
    @FocusState private var isPurchasePriceFocused: Bool
    @Environment(\.dismiss) private var dismiss

    /// Creates the sheet.
    init(viewModel: FixedAssetFormViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                valueSection
                detailsSection
                    .surfaceRows()
                if viewModel.asset != nil {
                    deleteSection
                        .surfaceRows()
                }
            }
            .groundBackground()
            .navigationTitle(viewModel.asset == nil ? Text("fixedAsset.title.add") : Text("fixedAsset.title.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert(deletionTitle, isPresented: $isConfirmingDeletion) {
                Button("review.delete", role: .destructive) {
                    Task { await delete() }
                }
                Button("form.cancel", role: .cancel) {}
            } message: {
                Text("fixedAsset.delete.message")
            }
            .alert("form.error.save", isPresented: $hasFailed) {
                Button("form.ok", role: .cancel) {}
            }
            .disabled(viewModel.isSaving)
        }
        .task {
            isValueFocused = viewModel.asset == nil
        }
    }

    // MARK: - Sections

    /// The value stands on the ground, without a card.
    private var valueSection: some View {
        Section {
            AmountField(text: $viewModel.valueText, isFocused: $isValueFocused, labelKey: "fixedAsset.value")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        } header: {
            Text("fixedAsset.value")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    private var detailsSection: some View {
        Section {
            FormFieldRow(captionKey: "debt.name", focus: $isNameFocused) {
                TextField(text: $viewModel.name, prompt: Text("fixedAsset.name.placeholder")) {
                    Text("debt.name")
                }
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
            }
            // Its date follows the typed value, without motion.
            DatePicker(selection: $viewModel.valueDate, in: ...viewModel.latestValueDate, displayedComponents: .date) {
                Text("fixedAsset.valueDate")
                    .foregroundStyle(Color(.inkSecondary))
            }
            purchasePriceRow
        } footer: {
            Text("fixedAsset.footer")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    private var purchasePriceRow: some View {
        FormFieldRow(captionKey: "fixedAsset.purchasePrice", focus: $isPurchasePriceFocused) {
            TextField(
                text: $viewModel.purchasePriceText,
                selection: $purchasePriceSelection,
                prompt: Text("debt.installment.placeholder")
            ) {
                Text("fixedAsset.purchasePrice")
            }
            .keyboardType(.decimalPad)
            .monospacedDigit()
            .groupsAmount(text: $viewModel.purchasePriceText, selection: $purchasePriceSelection)
        }
    }

    private var deleteSection: some View {
        Section {
            Button("fixedAsset.delete", role: .destructive) {
                isConfirmingDeletion = true
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("form.cancel", role: .cancel) {
                dismiss()
            }
            .tint(Color(.ink))
        }
        ToolbarItem(placement: .confirmationAction) {
            SheetPrimaryButton(titleKey: viewModel.asset == nil ? "form.add" : "form.save", isEnabled: viewModel.canSave) {
                Task { await save() }
            }
        }
    }

    // MARK: - Actions

    private func save() async {
        do {
            if try await viewModel.save() {
                dismiss()
            }
        } catch {
            hasFailed = true
        }
    }

    private func delete() async {
        do {
            try await viewModel.delete()
            dismiss()
        } catch {
            hasFailed = true
        }
    }

    // MARK: - Text

    private var deletionTitle: Text {
        Text("form.category.delete.title \(viewModel.asset?.name ?? "")")
    }
}

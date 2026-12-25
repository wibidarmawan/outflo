//
//  MoneyOwedFormView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// The sheet that adds or edits money owed to the owner; an existing item can also be marked as received or deleted here.
struct MoneyOwedFormView: View {
    // MARK: - Properties

    @State private var viewModel: MoneyOwedFormViewModel
    /// The receipt screen's ViewModel, made when the owner opens it.
    @State private var receiptViewModel: MoneyReceivedViewModel?
    @State private var isRecordingReceipt = false
    @State private var isConfirmingDeletion = false
    @State private var hasFailed = false
    @FocusState private var isAmountFocused: Bool
    @FocusState private var isNameFocused: Bool
    private let makeReceiptViewModel: @MainActor (MoneyOwed) -> MoneyReceivedViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the sheet.
    /// - Parameter makeReceiptViewModel: builds the ViewModel of the screen Mark as Received opens.
    init(viewModel: MoneyOwedFormViewModel, makeReceiptViewModel: @escaping @MainActor (MoneyOwed) -> MoneyReceivedViewModel) {
        _viewModel = State(initialValue: viewModel)
        self.makeReceiptViewModel = makeReceiptViewModel
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                detailsSection
                    .surfaceRows()
                if let moneyOwed = viewModel.moneyOwed {
                    if !moneyOwed.isSettled {
                        receiptSection(moneyOwed)
                    }
                    deleteSection
                        .surfaceRows()
                }
            }
            .groundBackground()
            .navigationTitle(viewModel.moneyOwed == nil ? Text("owed.title.add") : Text("owed.title.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .navigationDestination(isPresented: $isRecordingReceipt) {
                if let receiptViewModel {
                    // Closes the whole sheet, not only the pushed screen.
                    MoneyReceivedView(viewModel: receiptViewModel, onSaved: { dismiss() })
                }
            }
            .alert(deletionTitle, isPresented: $isConfirmingDeletion) {
                Button("review.delete", role: .destructive) {
                    Task { await delete() }
                }
                Button("form.cancel", role: .cancel) {}
            } message: {
                Text("owed.delete.message")
            }
            .alert("form.error.save", isPresented: $hasFailed) {
                Button("form.ok", role: .cancel) {}
            }
            .disabled(viewModel.isSaving)
        }
        .task {
            isAmountFocused = viewModel.moneyOwed == nil
        }
    }

    // MARK: - Sections

    /// The amount stands on the ground, without a card.
    private var amountSection: some View {
        Section {
            AmountField(text: $viewModel.amountText, isFocused: $isAmountFocused, labelKey: "owed.remaining")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        } header: {
            Text("owed.remaining")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    private var detailsSection: some View {
        Section {
            FormFieldRow(captionKey: "debt.name", focus: $isNameFocused) {
                TextField(text: $viewModel.name, prompt: Text("owed.name.placeholder")) {
                    Text("debt.name")
                }
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
            }
            Toggle(isOn: hasDueDateBinding) {
                Text("owed.dueDate")
                    .foregroundStyle(Color(.inkSecondary))
            }
            // The system's switch is green, which means money in here.
            .tint(.accentColor)
            if viewModel.hasDueDate {
                DatePicker(selection: $viewModel.dueDate, displayedComponents: .date) {
                    Text("owed.dueDate.day")
                        .foregroundStyle(Color(.inkSecondary))
                }
            }
        } footer: {
            Text("owed.footer")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    private func receiptSection(_ moneyOwed: MoneyOwed) -> some View {
        Section {
            FormActionButton(titleKey: "owed.markReceived", isEnabled: viewModel.canRecordReceipt) {
                receiptViewModel = makeReceiptViewModel(moneyOwed)
                isRecordingReceipt = true
            }
        }
    }

    private var deleteSection: some View {
        Section {
            Button("owed.delete", role: .destructive) {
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
            SheetPrimaryButton(titleKey: viewModel.moneyOwed == nil ? "form.add" : "form.save", isEnabled: viewModel.canSave) {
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
        Text("form.category.delete.title \(viewModel.moneyOwed?.name ?? "")")
    }

    // MARK: - Bindings

    /// Opens and closes the date row with the tab's own motion.
    private var hasDueDateBinding: Binding<Bool> {
        Binding(
            get: { viewModel.hasDueDate },
            set: { hasDueDate in
                withAnimation(AssetsAndDebtsMotion.listChange(reduceMotion: reduceMotion)) {
                    viewModel.hasDueDate = hasDueDate
                }
            }
        )
    }
}

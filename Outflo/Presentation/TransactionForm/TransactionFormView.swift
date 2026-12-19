//
//  TransactionFormView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The sheet that adds, edits or reviews one transaction: amount, category, note, date.
struct TransactionFormView: View {
    // MARK: - Constants

    /// The note field grows to three lines, then scrolls.
    private static let noteLineLimit = 1...3

    // MARK: - Properties

    @State private var viewModel: TransactionFormViewModel
    @State private var isSaving = false
    @State private var errorMessageKey: LocalizedStringKey?
    @FocusState private var isAmountFocused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    /// Creates the sheet.
    init(viewModel: TransactionFormViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                rawTextSection
                categorySection
                noteSection
                dateSection
            }
            .navigationTitle(titleKey)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert(errorMessageKey ?? "form.error.save", isPresented: isShowingError) {
                Button("form.ok", role: .cancel) {}
            }
            .disabled(isSaving)
        }
        .task {
            await viewModel.load()
            isAmountFocused = viewModel.mode == .add || viewModel.amount == nil
        }
    }

    // MARK: - Sections

    private var amountSection: some View {
        Section("form.amount") {
            HStack(spacing: 4) {
                Text(verbatim: "Rp")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("form.amount.placeholder", text: $viewModel.amountText)
                    .keyboardType(.decimalPad)
                    .focused($isAmountFocused)
                    .accessibilityLabel(Text("form.amount"))
            }
            .font(.title2.weight(.semibold))
            .monospacedDigit()
        }
    }

    /// The notification text, so the owner can read what an unrecognized notification said.
    @ViewBuilder
    private var rawTextSection: some View {
        if let transaction = viewModel.existingTransaction, transaction.parseResult == .unrecognized, let rawText = transaction.rawText {
            Section {
                Text(verbatim: rawText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            } header: {
                NeedsCheckLabel()
            }
        }
    }

    private var categorySection: some View {
        Section {
            NavigationLink {
                CategoryPickerView(viewModel: viewModel)
            } label: {
                LabeledContent("form.category") {
                    if let category = viewModel.category {
                        HStack(spacing: 8) {
                            Text(CategoryDisplayName.name(for: category, language: AppLanguage(locale: locale)))
                            CategoryIcon(category: category, size: 22)
                                .accessibilityHidden(true)
                        }
                    } else {
                        Text("form.category.none")
                    }
                }
            }
        }
    }

    private var noteSection: some View {
        Section {
            TextField("form.note.placeholder", text: $viewModel.note, axis: .vertical)
                .lineLimit(Self.noteLineLimit)
                .textInputAutocapitalization(.sentences)
        } header: {
            Text("form.note")
        }
    }

    private var dateSection: some View {
        Section {
            DatePicker("form.date", selection: $viewModel.date)
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("form.cancel", role: .cancel) {
                dismiss()
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button(primaryKey) {
                Task { await submit() }
            }
            .disabled(!viewModel.canSave || isSaving)
        }
    }

    // MARK: - Actions

    private func submit() async {
        isSaving = true
        defer { isSaving = false }
        do {
            if case .review = viewModel.mode {
                try await viewModel.confirm()
            } else {
                try await viewModel.save()
            }
            dismiss()
        } catch {
            errorMessageKey = "form.error.save"
        }
    }

    // MARK: - Text

    private var titleKey: LocalizedStringKey {
        switch viewModel.mode {
        case .add: "form.title.add"
        case .edit: "form.title.edit"
        case .review: "form.title.review"
        }
    }

    private var primaryKey: LocalizedStringKey {
        switch viewModel.mode {
        case .add: "form.add"
        case .edit: "form.save"
        case .review: "form.confirm"
        }
    }

    // MARK: - Bindings

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { errorMessageKey != nil },
            set: { isShowing in
                if !isShowing {
                    errorMessageKey = nil
                }
            }
        )
    }
}

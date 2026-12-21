//
//  TransactionFormView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The sheet that adds, edits or reviews one transaction: kind, amount, category or wallets, note, date.
struct TransactionFormView: View {
    // MARK: - Constants

    /// The note field grows to three lines, then scrolls.
    private static let noteLineLimit = 1...3

    // MARK: - Properties

    @State private var viewModel: TransactionFormViewModel
    @State private var isSaving = false
    @State private var errorMessageKey: LocalizedStringKey?
    @State private var shouldDismissAfterError = false
    @State private var isShowingRulePrompt = false
    @State private var isShowingApplyPrompt = false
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
                kindSection
                amountSection
                rawTextSection
                detailsSection
                noteSection
                dateSection
            }
            .navigationTitle(titleKey)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert(errorMessageKey ?? "form.error.save", isPresented: isShowingError) {
                Button("form.ok", role: .cancel) {
                    if shouldDismissAfterError {
                        shouldDismissAfterError = false
                        dismiss()
                    }
                }
            }
            .alert(rulePromptTitle, isPresented: $isShowingRulePrompt) {
                Button("rule.prompt.always") {
                    Task { await rememberRule() }
                }
                Button("rule.prompt.once", role: .cancel) {
                    dismiss()
                }
            }
            .alert("rule.apply.title \(viewModel.pendingMatchCount)", isPresented: $isShowingApplyPrompt) {
                Button("rule.apply.confirm") {
                    Task { await applyRuleToPending() }
                }
                Button("rule.apply.skip", role: .cancel) {
                    dismiss()
                }
            }
            .disabled(isSaving)
        }
        .task {
            await viewModel.load()
            isAmountFocused = viewModel.mode == .add || viewModel.amount == nil
        }
    }

    // MARK: - Sections

    /// Expense / Income / Transfer above the grouped sections; no segment is selected while the kind is unknown.
    private var kindSection: some View {
        Section {
            Picker(selection: $viewModel.kind) {
                Text("form.kind.expense").tag(Optional(TransactionFormViewModel.FormKind.expense))
                Text("form.kind.income").tag(Optional(TransactionFormViewModel.FormKind.income))
                Text("form.kind.transfer").tag(Optional(TransactionFormViewModel.FormKind.transfer))
            } label: {
                EmptyView()
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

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

    /// Category and wallet for an expense or income, From and To for a transfer, nothing until a kind is chosen.
    @ViewBuilder
    private var detailsSection: some View {
        switch viewModel.kind {
        case .expense, .income:
            Section {
                categoryRow
                walletRow(titleKey: "form.wallet", selection: $viewModel.wallet, offersNoWallet: true)
            }
        case .transfer:
            Section {
                walletRow(titleKey: "form.wallet.from", selection: $viewModel.wallet, offersNoWallet: false)
                walletRow(titleKey: "form.wallet.to", selection: $viewModel.destinationWallet, offersNoWallet: false)
            }
        case nil:
            EmptyView()
        }
    }

    private var categoryRow: some View {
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

    /// A row that pushes the wallet picker; an empty transfer side shows no value until one is chosen.
    private func walletRow(titleKey: LocalizedStringKey, selection: Binding<Wallet?>, offersNoWallet: Bool) -> some View {
        NavigationLink {
            WalletPickerView(titleKey: titleKey, wallets: viewModel.wallets, offersNoWallet: offersNoWallet, selection: selection)
        } label: {
            LabeledContent(titleKey) {
                if let wallet = selection.wrappedValue {
                    HStack(spacing: 8) {
                        Text(WalletDisplayName.name(for: wallet, language: AppLanguage(locale: locale)))
                        WalletIcon(wallet: wallet, size: 22)
                            .accessibilityHidden(true)
                    }
                } else if offersNoWallet {
                    Text("wallet.none")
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
            switch viewModel.mode {
            case .review, .reviewAsTransfer:
                try await viewModel.confirm()
            case .add, .edit:
                try await viewModel.save()
            }
            if viewModel.ruleSuggestion != nil {
                isShowingRulePrompt = true
            } else {
                dismiss()
            }
        } catch DomainError.sameWallet {
            errorMessageKey = "form.error.sameWallet"
        } catch {
            errorMessageKey = "form.error.save"
        }
    }

    private func rememberRule() async {
        do {
            try await viewModel.rememberSuggestedRule()
            if viewModel.pendingMatchCount > 0 {
                isShowingApplyPrompt = true
            } else {
                dismiss()
            }
        } catch {
            shouldDismissAfterError = true
            errorMessageKey = "form.error.save"
        }
    }

    private func applyRuleToPending() async {
        do {
            try await viewModel.applySuggestedRuleToPending()
            dismiss()
        } catch {
            shouldDismissAfterError = true
            errorMessageKey = "form.error.save"
        }
    }

    // MARK: - Text

    private var rulePromptTitle: Text {
        guard let suggestion = viewModel.ruleSuggestion else {
            return Text(verbatim: "")
        }
        let categoryName = CategoryDisplayName.name(for: viewModel.ruleSuggestionCategory, language: AppLanguage(locale: locale))
        return Text("rule.prompt.title \(suggestion.label) \(categoryName)")
    }

    private var titleKey: LocalizedStringKey {
        switch viewModel.mode {
        case .add: "form.title.add"
        case .edit: "form.title.edit"
        case .review, .reviewAsTransfer: "form.title.review"
        }
    }

    private var primaryKey: LocalizedStringKey {
        switch viewModel.mode {
        case .add: "form.add"
        case .edit: "form.save"
        case .review, .reviewAsTransfer: "form.confirm"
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

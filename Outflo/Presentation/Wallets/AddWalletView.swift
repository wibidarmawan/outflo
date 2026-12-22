//
//  AddWalletView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import SwiftUI

/// The Add Wallet sheet: the presets by type, then a screen for the name and current balance.
struct AddWalletView: View {
    // MARK: - Properties

    @State private var viewModel: AddWalletViewModel
    @State private var path: [AddWalletViewModel.Entry] = []
    @Environment(\.dismiss) private var dismiss

    /// Creates the sheet.
    init(viewModel: AddWalletViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(viewModel.presetsByType, id: \.type) { group in
                    Section {
                        ForEach(group.entries) { entry in
                            NavigationLink(value: entry) {
                                EntryLabel(entry: entry)
                            }
                        }
                    } header: {
                        // A one-entry group (Cash, Other) would repeat its row's name as its header.
                        if group.entries.count > 1 {
                            Text(WalletTypeText.key(for: group.type))
                        }
                    }
                }
                .surfaceRows()
            }
            .listStyle(.insetGrouped)
            .groundBackground()
            .navigationTitle(Text("wallets.add"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: AddWalletViewModel.Entry.self) { entry in
                WalletDetailsForm(viewModel: viewModel, entry: entry, onSaved: { dismiss() })
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("form.cancel", role: .cancel) {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Type text

/// The plural section title of a wallet type.
private enum WalletTypeText {
    static func key(for type: WalletType) -> LocalizedStringKey {
        switch type {
        case .bank: "wallet.type.bank"
        case .ewallet: "wallet.type.ewallet"
        case .cash: "wallet.type.cash"
        case .other: "wallet.type.other"
        }
    }
}

// MARK: - Entry label

/// A preset's chip and name; the custom entry shows the "Other" chip and name.
private struct EntryLabel: View {
    // MARK: - Properties

    let entry: AddWalletViewModel.Entry
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        HStack(spacing: 12) {
            EntryIcon(entry: entry)
            Text(verbatim: EntryName.name(for: entry, language: AppLanguage(locale: locale)))
        }
    }
}

/// The chip of a preset or of a custom wallet.
private struct EntryIcon: View {
    let entry: AddWalletViewModel.Entry
    var size: CGFloat = 28

    var body: some View {
        switch entry {
        case .preset(let preset):
            WalletIcon(colorKey: preset.colorKey, symbolName: preset.symbolName, size: size)
        case .custom:
            WalletIcon(colorKey: WalletPresets.otherStyle.colorKey, symbolName: WalletPresets.otherStyle.symbolName, size: size)
        }
    }
}

/// The name an entry shows: a preset's display name, and "Other" for the custom wallet.
private enum EntryName {
    private static let otherKey = "wallet.type.other"

    static func name(for entry: AddWalletViewModel.Entry, language: AppLanguage) -> String {
        switch entry {
        case .preset(let preset):
            WalletDisplayName.name(forPreset: preset, language: language)
        case .custom:
            Localizer.string(otherKey, language: language)
        }
    }
}

// MARK: - Details form

/// The chosen entry, its name (required only for a custom wallet) and its current balance.
private struct WalletDetailsForm: View {
    // MARK: - Properties

    @Bindable var viewModel: AddWalletViewModel
    let entry: AddWalletViewModel.Entry
    let onSaved: () -> Void
    @State private var isSaving = false
    @State private var failureKey: LocalizedStringKey?
    @FocusState private var focusedField: Field?
    @Environment(\.locale) private var locale

    private enum Field {
        case name, balance
    }

    // MARK: - Body

    var body: some View {
        Form {
            Group {
                Section {
                    HStack(spacing: 12) {
                        EntryIcon(entry: entry, size: 44)
                        TextField(text: $viewModel.name, prompt: namePrompt) {
                            Text("wallet.name")
                        }
                        .font(.title3.weight(.semibold))
                        .textInputAutocapitalization(.words)
                        .focused($focusedField, equals: .name)
                    }
                } header: {
                    Text("wallet.name")
                }
                Section {
                    HStack(spacing: 4) {
                        Text(verbatim: "Rp")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        TextField("form.amount.placeholder", text: $viewModel.balanceText)
                            .keyboardType(.decimalPad)
                            .focused($focusedField, equals: .balance)
                            .accessibilityLabel(Text("wallet.balance.current"))
                    }
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                } header: {
                    Text("wallet.balance.current")
                }
            }
            .surfaceRows()
        }
        .groundBackground()
        .navigationTitle(Text(verbatim: EntryName.name(for: entry, language: AppLanguage(locale: locale))))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("form.add") {
                    Task { await save() }
                }
                .disabled(!viewModel.canSave || isSaving)
            }
        }
        .alert(failureKey ?? "form.error.save", isPresented: isShowingFailure) {
            Button("form.ok", role: .cancel) {}
        }
        .disabled(isSaving)
        .onAppear {
            viewModel.select(entry)
            focusedField = viewModel.isCustom ? .name : .balance
        }
    }

    // MARK: - Actions

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await viewModel.save()
            onSaved()
        } catch DomainError.duplicateWalletName {
            failureKey = "wallet.error.duplicateName"
        } catch {
            failureKey = "form.error.save"
        }
    }

    // MARK: - Text

    /// A preset suggests its own name, which a blank field keeps; a custom wallet asks for one.
    private var namePrompt: Text {
        switch entry {
        case .preset:
            Text(verbatim: EntryName.name(for: entry, language: AppLanguage(locale: locale)))
        case .custom:
            Text("wallet.name")
        }
    }

    // MARK: - Bindings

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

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
                                .foregroundStyle(Color(.inkSecondary))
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
                    .tint(Color(.ink))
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
                .foregroundStyle(Color(.ink))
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
    // MARK: - Constants

    private static let iconSize: CGFloat = 46

    // MARK: - Properties

    @Bindable var viewModel: AddWalletViewModel
    let entry: AddWalletViewModel.Entry
    let onSaved: () -> Void
    @State private var isSaving = false
    @State private var failureKey: LocalizedStringKey?
    @FocusState private var isNameFocused: Bool
    @FocusState private var isBalanceFocused: Bool
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    EntryIcon(entry: entry, size: Self.iconSize)
                    TextField(text: $viewModel.name, prompt: namePrompt) {
                        Text("wallet.name")
                    }
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color(.ink))
                    .textInputAutocapitalization(.words)
                    .focused($isNameFocused)
                }
            } header: {
                Text("wallet.name")
                    .foregroundStyle(Color(.inkSecondary))
            }
            .surfaceRows()
            Section {
                AmountField(text: $viewModel.balanceText, isFocused: $isBalanceFocused, labelKey: "wallet.balance.current")
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } header: {
                Text("wallet.balance.current")
                    .foregroundStyle(Color(.inkSecondary))
            }
        }
        .groundBackground()
        .navigationTitle(Text(verbatim: EntryName.name(for: entry, language: AppLanguage(locale: locale))))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                SheetPrimaryButton(titleKey: "form.add", isEnabled: viewModel.canSave && !isSaving) {
                    Task { await save() }
                }
            }
        }
        .alert(failureKey ?? "form.error.save", isPresented: isShowingFailure) {
            Button("form.ok", role: .cancel) {}
        }
        .disabled(isSaving)
        .onAppear {
            viewModel.select(entry)
            if viewModel.isCustom {
                isNameFocused = true
            } else {
                isBalanceFocused = true
            }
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

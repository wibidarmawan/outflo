//
//  WalletPickerView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import SwiftUI

/// The wallet list the form pushes for its Wallet, From or To row: icon, name and a checkmark.
/// From and To also offer the people who owe the owner.
struct WalletPickerView: View {
    // MARK: - Types

    /// The people a transfer side can name instead of a wallet.
    struct People {
        let items: [MoneyOwed]
        let selected: MoneyOwedParty?
        /// True for To: money can be lent to someone new, not given back by them.
        let offersNew: Bool
        let choose: (MoneyOwedParty, String) -> Void
    }

    // MARK: - Properties

    private let titleKey: LocalizedStringKey
    private let wallets: [Wallet]
    private let offersNoWallet: Bool
    private let people: People?
    @State private var isAddingPerson = false
    @State private var newPersonName = ""
    @Binding private var selection: Wallet?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    /// Creates the picker.
    /// - Parameters:
    ///   - titleKey: the row it was opened from ("Wallet", "From" or "To").
    ///   - wallets: the wallets to choose from, in display order.
    ///   - offersNoWallet: adds a "No wallet" row; expenses and income may have none, transfers may not.
    ///   - selection: the chosen wallet.
    ///   - people: nil hides the Money Owed section.
    init(
        titleKey: LocalizedStringKey,
        wallets: [Wallet],
        offersNoWallet: Bool,
        selection: Binding<Wallet?>,
        people: People? = nil
    ) {
        self.titleKey = titleKey
        self.wallets = wallets
        self.offersNoWallet = offersNoWallet
        _selection = selection
        self.people = people
    }

    // MARK: - Body

    var body: some View {
        List {
            Group {
                if offersNoWallet {
                    Section {
                        walletRow(nil)
                    }
                }
                Section {
                    ForEach(wallets) { wallet in
                        walletRow(wallet)
                    }
                }
                if let people, !people.items.isEmpty || people.offersNew {
                    peopleSection(people)
                }
            }
            .surfaceRows()
        }
        .listStyle(.insetGrouped)
        .groundBackground()
        .navigationTitle(Text(titleKey))
        .navigationBarTitleDisplayMode(.inline)
        .alert("form.party.new", isPresented: $isAddingPerson) {
            TextField("form.party.name", text: $newPersonName)
                .textInputAutocapitalization(.words)
            Button("form.cancel", role: .cancel) {}
            Button("form.add") {
                let name = trimmedPersonName
                choose(.new(name: name), name: name)
            }
            .disabled(trimmedPersonName.isEmpty)
        }
    }

    // MARK: - Subviews

    private func peopleSection(_ people: People) -> some View {
        Section("owed.title") {
            ForEach(people.items) { item in
                personRow(
                    name: item.name,
                    remaining: item.remainingAmount,
                    isSelected: people.selected == .existing(id: item.id)
                ) {
                    choose(.existing(id: item.id), name: item.name)
                }
            }
            if case .new(let name) = people.selected {
                personRow(name: name, remaining: nil, isSelected: true) {
                    dismiss()
                }
            }
            if people.offersNew {
                Button("form.party.new", systemImage: "plus") {
                    newPersonName = ""
                    isAddingPerson = true
                }
            }
        }
    }

    /// One person with what they still owe; nil for someone not saved yet.
    private func personRow(name: String, remaining: Decimal?, isSelected: Bool, select: @escaping () -> Void) -> some View {
        Button(action: select) {
            HStack(spacing: 12) {
                KindIcon(symbolName: MoneyOwedCard.symbolName)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: name)
                        .foregroundStyle(Color(.ink))
                    if let remaining {
                        remainingText(remaining)
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(Color(.inkSecondary))
                    }
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func remainingText(_ remaining: Decimal) -> Text {
        guard remaining > 0 else {
            return Text("debt.paidOff")
        }
        return Text(verbatim: MoneyFormatter.string(remaining, language: AppLanguage(locale: locale)))
    }

    private var trimmedPersonName: String {
        newPersonName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func choose(_ party: MoneyOwedParty, name: String) {
        people?.choose(party, name)
        dismiss()
    }

    /// A row that selects `wallet`; nil is the "No wallet" row.
    private func walletRow(_ wallet: Wallet?) -> some View {
        let isSelected = wallet?.id == selection?.id
        return Button {
            selection = wallet
            dismiss()
        } label: {
            HStack(spacing: 12) {
                WalletIcon(wallet: wallet)
                    .accessibilityHidden(true)
                Text(WalletDisplayName.name(for: wallet, language: AppLanguage(locale: locale)))
                    // `Color(.ink)`: a plain `.primary` would take the button's accent tint.
                    .foregroundStyle(Color(.ink))
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

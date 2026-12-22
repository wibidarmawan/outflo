//
//  WalletPickerView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import SwiftUI

/// The wallet list the form pushes for its Wallet, From or To row: icon, name and a checkmark.
struct WalletPickerView: View {
    // MARK: - Properties

    private let titleKey: LocalizedStringKey
    private let wallets: [Wallet]
    private let offersNoWallet: Bool
    @Binding private var selection: Wallet?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    /// Creates the picker.
    /// - Parameters:
    ///   - titleKey: the row it was opened from ("Wallet", "From" or "To").
    ///   - wallets: the wallets to choose from, in display order.
    ///   - offersNoWallet: adds a "No wallet" row; expenses and income may have none, transfers may not.
    ///   - selection: the chosen wallet.
    init(titleKey: LocalizedStringKey, wallets: [Wallet], offersNoWallet: Bool, selection: Binding<Wallet?>) {
        self.titleKey = titleKey
        self.wallets = wallets
        self.offersNoWallet = offersNoWallet
        _selection = selection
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
            }
            .surfaceRows()
        }
        .listStyle(.insetGrouped)
        .groundBackground()
        .navigationTitle(Text(titleKey))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Subviews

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
                    // `Color.primary`: a plain `.primary` would take the button's accent tint.
                    .foregroundStyle(Color.primary)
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

//
//  AddWalletViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import Foundation
import Observation

/// State for the Add Wallet sheet: pick a preset or a custom wallet, then enter its balance.
@Observable
@MainActor
final class AddWalletViewModel: Identifiable {
    // MARK: - Types

    /// One choice in the preset list.
    enum Entry: Hashable, Identifiable {
        case preset(WalletPreset)
        /// A wallet of type `.other` with a name the owner types.
        case custom

        var id: String {
            switch self {
            case .preset(let preset): preset.key
            case .custom: Self.customID
            }
        }

        private static let customID = "custom"

        func hash(into hasher: inout Hasher) {
            hasher.combine(id)
        }
    }

    // MARK: - State

    /// The presets grouped by type in `WalletType.allCases` order; `.other` holds the single custom entry.
    let presetsByType: [(type: WalletType, entries: [Entry])]
    /// The chosen preset; nil for a custom wallet or before a choice.
    private(set) var selectedPreset: WalletPreset?
    /// True when the owner chose a custom wallet.
    private(set) var isCustom = false
    /// The wallet name; optional for a preset, where blank means the preset's name.
    var name = ""
    /// The current balance as typed.
    var balanceText = ""

    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let addWallet: AddWallet

    // MARK: - Init

    /// Creates the view model.
    /// - Parameter language: decides the balance's separators.
    init(language: AppLanguage, addWallet: AddWallet) {
        self.language = language
        self.addWallet = addWallet
        presetsByType = WalletType.allCases.map { type in
            guard type != .other else {
                return (type, [.custom])
            }
            return (type, WalletPresets.all.filter { $0.type == type }.map(Entry.preset))
        }
    }

    // MARK: - Derived

    /// True when a balance of 0 or more is typed and, for a custom wallet, a name.
    var canSave: Bool {
        guard selectedPreset != nil || isCustom, let balance, balance >= 0 else {
            return false
        }
        return !isCustom || !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var currentEntry: Entry? {
        if isCustom {
            return .custom
        }
        return selectedPreset.map(Entry.preset)
    }

    private var balance: Decimal? {
        AmountInput.parse(balanceText, language: language)
    }

    // MARK: - Actions

    /// Chooses a preset or the custom wallet; a different choice clears the typed name.
    func select(_ entry: Entry) {
        if entry != currentEntry {
            name = ""
        }
        switch entry {
        case .preset(let preset):
            selectedPreset = preset
            isCustom = false
        case .custom:
            selectedPreset = nil
            isCustom = true
        }
    }

    /// Stores the wallet.
    /// - Throws: `DomainError.duplicateWalletName` when the name exists; `.invalidAmount` when the balance is not valid.
    func save() async throws {
        guard canSave, let balance else {
            throw DomainError.invalidAmount
        }
        _ = try await addWallet(preset: selectedPreset, name: name, balance: balance)
    }
}

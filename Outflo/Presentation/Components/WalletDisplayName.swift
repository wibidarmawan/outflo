//
//  WalletDisplayName.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain

/// The name shown for a wallet: the cash preset under its own name is translated, others are shown as stored.
enum WalletDisplayName {
    private static let cashPresetKey = "cash"
    private static let cashKey = "wallet.type.cash"
    private static let noWalletKey = "wallet.none"

    /// Returns the display name of `wallet` in `language`; nil means no wallet.
    static func name(for wallet: Wallet?, language: AppLanguage) -> String {
        guard let wallet else {
            return Localizer.string(noWalletKey, language: language)
        }
        return name(wallet.name, presetKey: wallet.presetKey, language: language)
    }

    /// Returns the display name of a preset not stored yet, in `language`.
    static func name(forPreset preset: WalletPreset, language: AppLanguage) -> String {
        name(preset.name, presetKey: preset.key, language: language)
    }

    /// A cash wallet still named like its preset ("Cash") is translated; a renamed one keeps its name.
    private static func name(_ storedName: String, presetKey: String?, language: AppLanguage) -> String {
        guard presetKey == cashPresetKey, storedName == WalletPresets.preset(key: cashPresetKey)?.name else {
            return storedName
        }
        return Localizer.string(cashKey, language: language)
    }
}

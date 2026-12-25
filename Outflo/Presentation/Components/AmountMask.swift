//
//  AmountMask.swift
//  Outflo
//
//  Created by Wibi Darmawan on 23/12/26.
//

import Domain
import SwiftUI

extension EnvironmentValues {
    /// True while Summary, Assets & Debts and Wallets show dots instead of amounts.
    @Entry var hidesAmounts = false
}

/// Replaces formatted amounts while the owner hides them; the dots give away neither the length nor the sign.
struct AmountMask: Equatable {
    // MARK: - Constants

    private static let dots = "••••••"
    /// Short enough for a calendar cell.
    private static let cellDots = "•••"
    private static let spokenKey = "amounts.hidden"

    // MARK: - Properties

    let isHidden: Bool
    /// The language VoiceOver reads the replacement in.
    let language: AppLanguage

    // MARK: - Text

    /// Returns `amount`, or six dots while amounts are hidden.
    func shown(_ amount: String) -> String {
        isHidden ? Self.dots : amount
    }

    /// Returns a calendar cell's `amount`, or three dots while amounts are hidden.
    func cell(_ amount: String) -> String {
        isHidden ? Self.cellDots : amount
    }

    /// Returns what VoiceOver reads: `amount`, or "Amount hidden".
    func spoken(_ amount: String) -> String {
        isHidden ? Localizer.string(Self.spokenKey, language: language) : amount
    }
}

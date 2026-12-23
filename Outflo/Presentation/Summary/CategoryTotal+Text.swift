//
//  CategoryTotal+Text.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation

extension CategoryTotal {
    private static let shareFractionDigits = 1

    /// Returns the category's share of the month: "36.4%".
    func shareText(language: AppLanguage) -> String {
        share.formatted(.percent.precision(.fractionLength(Self.shareFractionDigits)).locale(language.formattingLocale))
    }

    /// Returns what VoiceOver reads after the category's name: the amount with "Rp", unless `mask` hides it, and the share.
    func spokenValue(mask: AmountMask) -> String {
        "\(mask.spoken(MoneyFormatter.string(total, language: mask.language))), \(shareText(language: mask.language))"
    }
}

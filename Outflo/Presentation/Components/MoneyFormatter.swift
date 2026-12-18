//
//  MoneyFormatter.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

/// Formats rupiah amounts for the chosen language: "Rp31,000" in English, "Rp31.000" in Indonesian.
enum MoneyFormatter {
    private static let currencyPrefix = "Rp"
    private static let fractionDigits = 0...2

    /// Returns `amount` as rupiah with 0 to 2 fraction digits.
    static func string(_ amount: Decimal, language: AppLanguage) -> String {
        let number = amount.formatted(.number.locale(language.formattingLocale).precision(.fractionLength(fractionDigits)))
        return currencyPrefix + number
    }
}

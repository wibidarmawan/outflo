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
    /// The typographic minus (U+2212), which lines up with digits in tabular figures.
    private static let minusSign = "\u{2212}"
    private static let plusSign = "+"

    /// Returns `amount` as rupiah with 0 to 2 fraction digits.
    static func string(_ amount: Decimal, language: AppLanguage) -> String {
        let number = amount.formatted(.number.locale(language.formattingLocale).precision(.fractionLength(fractionDigits)))
        return currencyPrefix + number
    }

    /// Returns a balance that may be negative, with the minus before "Rp" ("−Rp5,000").
    static func signedString(_ amount: Decimal, language: AppLanguage) -> String {
        guard amount < 0 else {
            return string(amount, language: language)
        }
        return minusSign + string(-amount, language: language)
    }

    /// Returns a net figure with its sign: "+Rp5,000", "−Rp5,000", or "Rp0".
    static func netString(_ amount: Decimal, language: AppLanguage) -> String {
        guard amount > 0 else {
            return signedString(amount, language: language)
        }
        return plusSign + string(amount, language: language)
    }

    /// Returns `amount` as whole rupiah, for averages where cents are noise ("avg Rp122,178/day").
    static func wholeString(_ amount: Decimal, language: AppLanguage) -> String {
        let number = amount.formatted(.number.locale(language.formattingLocale).precision(.fractionLength(0)))
        return currencyPrefix + number
    }
}

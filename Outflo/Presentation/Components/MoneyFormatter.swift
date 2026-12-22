//
//  MoneyFormatter.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

/// Formats rupiah amounts for the chosen language: "Rp31,000" in English, "Rp31.000" in Indonesian.
/// The plain and compact styles leave out "Rp"; VoiceOver text always uses the "Rp" ones.
enum MoneyFormatter {
    private static let currencyPrefix = "Rp"
    private static let fractionDigits = 0...2
    /// The typographic minus (U+2212), which lines up with digits in tabular figures.
    private static let minusSign = "\u{2212}"
    private static let plusSign = "+"

    private static let thousand: Decimal = 1_000
    private static let million: Decimal = 1_000_000
    /// The smallest amount that rounds to one thousand in a calendar cell.
    private static let smallestCellThousand: Decimal = 500
    /// The smallest amount that rounds to one million in a calendar cell.
    private static let smallestCellMillion: Decimal = 999_500
    /// From this amount on, a calendar cell has no room for a decimal.
    private static let wholeCellMillion: Decimal = 100_000_000
    private static let belowThousandKey = "money.belowThousand"
    private static let cellMillionKey = "money.million.cell %@"
    private static let totalMillionKey = "money.million.total %@"

    // MARK: - With "Rp"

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

    // MARK: - Without "Rp"

    /// Returns `amount` with 0 to 2 fraction digits: "31,000".
    static func plain(_ amount: Decimal, language: AppLanguage) -> String {
        number(amount, fractionDigits: fractionDigits, language: language)
    }

    /// Returns an amount that may be negative, with a typographic minus: "−5,000".
    static func plainSigned(_ amount: Decimal, language: AppLanguage) -> String {
        guard amount < 0 else {
            return plain(amount, language: language)
        }
        return minusSign + plain(-amount, language: language)
    }

    /// Returns a net figure with its sign: "+5,000", "−5,000", or "0".
    static func plainNet(_ amount: Decimal, language: AppLanguage) -> String {
        guard amount > 0 else {
            return plainSigned(amount, language: language)
        }
        return plusSign + plain(amount, language: language)
    }

    /// Returns `amount` as whole rupiah, for averages: "101,555".
    static func plainWhole(_ amount: Decimal, language: AppLanguage) -> String {
        number(amount, fractionDigits: 0...0, language: language)
    }

    // MARK: - Compact

    /// Returns an amount short enough for a calendar cell: "45" for 45 thousand, "9.5M" for 9.5 million.
    static func compactCell(_ amount: Decimal, language: AppLanguage) -> String {
        guard amount > 0 else {
            return plainWhole(amount, language: language)
        }
        guard amount >= smallestCellThousand else {
            return Localizer.string(belowThousandKey, language: language)
        }
        guard amount >= smallestCellMillion else {
            return number(amount / thousand, fractionDigits: 0...0, language: language)
        }
        return millions(
            amount,
            key: cellMillionKey,
            fractionDigits: amount < wholeCellMillion ? 0...1 : 0...0,
            language: language
        )
    }

    /// Returns the donut's total: "2.23M" from one million on, the full number below that.
    static func compactTotal(_ amount: Decimal, language: AppLanguage) -> String {
        guard amount >= million else {
            return plain(amount, language: language)
        }
        return millions(amount, key: totalMillionKey, fractionDigits: 0...2, language: language)
    }

    // MARK: - Helpers

    /// Returns `amount` in millions inside the localized suffix at `key`.
    private static func millions(
        _ amount: Decimal,
        key: String,
        fractionDigits: ClosedRange<Int>,
        language: AppLanguage
    ) -> String {
        let count = number(amount / million, fractionDigits: fractionDigits, language: language)
        return String(format: Localizer.string(key, language: language), count)
    }

    /// Returns `value` with the language's separators, rounding halves away from zero.
    private static func number(_ value: Decimal, fractionDigits: ClosedRange<Int>, language: AppLanguage) -> String {
        value.formatted(
            .number
                .locale(language.formattingLocale)
                .precision(.fractionLength(fractionDigits))
                .rounded(rule: .toNearestOrAwayFromZero)
        )
    }
}

//
//  AmountInput.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import Foundation

/// Reads and writes a typed rupiah amount in the chosen language's number format ("31,000" / "31.000").
enum AmountInput {
    // MARK: - Constants

    private static let currencyPrefix = "Rp"
    private static let posixLocale = Locale(identifier: "en_US_POSIX")
    private static let fractionDigits = 0...2
    /// Digits between grouping separators ("1,000,000").
    private static let digitsPerGroup = 3

    // MARK: - Parsing

    /// Reads "31,000" / "7,500.50" in English and "31.000" / "7.500,50" in Indonesian; an optional "Rp" is ignored.
    /// - Returns: The amount, or nil when `text` is not a number in `language`'s format.
    static func parse(_ text: String, language: AppLanguage) -> Decimal? {
        let locale = language.formattingLocale
        let groupingSeparator = locale.groupingSeparator ?? ","
        let decimalSeparator = locale.decimalSeparator ?? "."
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix(currencyPrefix) {
            cleaned = String(cleaned.dropFirst(currencyPrefix.count)).trimmingCharacters(in: .whitespaces)
        }
        let parts = cleaned.components(separatedBy: decimalSeparator)
        guard parts.count <= 2, let integerPart = parts.first,
              let wholeDigits = groupedDigits(integerPart, separator: groupingSeparator) else {
            return nil
        }
        let fraction = parts.count == 2 ? parts[1] : ""
        guard fraction.allSatisfy(isASCIIDigit) else {
            return nil
        }
        return Decimal(string: fraction.isEmpty ? wholeDigits : wholeDigits + "." + fraction, locale: posixLocale)
    }

    // MARK: - Formatting

    /// `amount` as the owner would type it, without "Rp", for prefilling a field.
    static func text(for amount: Decimal, language: AppLanguage) -> String {
        amount.formatted(.number.locale(language.formattingLocale).precision(.fractionLength(fractionDigits)))
    }

    /// Adds grouping separators after an edit: "123123" becomes "123,123" in English.
    /// A separator the owner typed or pasted in the wrong place stays, so "1,5" is still rejected instead of becoming 15.
    /// - Parameters:
    ///   - text: the text after the edit.
    ///   - previous: the text before it.
    /// - Returns: The grouped text, or `text` unchanged when it can't be grouped safely.
    static func grouped(_ text: String, previous: String, language: AppLanguage) -> String {
        let separator = language.formattingLocale.groupingSeparator ?? ","
        guard let result = regrouped(text, language: language) else {
            return text
        }
        let addedSeparator = insertedText(in: text, previous: previous).contains(separator)
        let previousWasGrouped = previous.isEmpty || regrouped(previous, language: language) == previous
        guard !text.contains(separator) || (previousWasGrouped && !addedSeparator) else {
            return text
        }
        return result
    }

    /// Where the caret goes in `grouped` so the same digits stay after it. It never lands right after a separator,
    /// where deleting would only remove a separator that comes straight back.
    /// - Parameters:
    ///   - caret: the caret's offset in `text`.
    ///   - grouped: `text` with its separators changed.
    static func caretOffset(_ caret: Int, in text: String, movedTo grouped: String, language: AppLanguage) -> Int {
        let separator = language.formattingLocale.groupingSeparator ?? ","
        var remaining = text.dropFirst(caret).count { String($0) != separator }
        var offset = grouped.count
        for character in grouped.reversed() {
            let isSeparator = String(character) == separator
            guard remaining > 0 || isSeparator else {
                break
            }
            offset -= 1
            if !isSeparator {
                remaining -= 1
            }
        }
        return offset
    }

    // MARK: - Helpers

    /// `text` with its separators where they belong; nil when it isn't digits with at most one decimal separator.
    private static func regrouped(_ text: String, language: AppLanguage) -> String? {
        let locale = language.formattingLocale
        let separator = locale.groupingSeparator ?? ","
        let decimalSeparator = locale.decimalSeparator ?? "."
        let parts = text.components(separatedBy: decimalSeparator)
        guard parts.count <= 2, let integerPart = parts.first else {
            return nil
        }
        let digits = integerPart.replacingOccurrences(of: separator, with: "")
        guard !digits.isEmpty, digits.allSatisfy(isASCIIDigit), parts.dropFirst().allSatisfy({ $0.allSatisfy(isASCIIDigit) }) else {
            return nil
        }
        let groupedDigits = digits.enumerated().reduce(into: "") { result, digit in
            if digit.offset > 0, (digits.count - digit.offset).isMultiple(of: digitsPerGroup) {
                result += separator
            }
            result.append(digit.element)
        }
        return ([groupedDigits] + parts.dropFirst()).joined(separator: decimalSeparator)
    }

    /// The part of `text` that isn't in `previous`, taking the edit as one change in one place.
    private static func insertedText(in text: String, previous: String) -> Substring {
        let prefixLength = zip(text, previous).prefix { $0 == $1 }.count
        let rest = text.dropFirst(prefixLength)
        let suffixLength = zip(rest.reversed(), previous.dropFirst(prefixLength).reversed()).prefix { $0 == $1 }.count
        return rest.dropLast(suffixLength)
    }

    /// The digits of `text` when its grouping is valid ("1,000,000" in English): groups after the first have exactly 3 digits.
    /// A misplaced separator ("1,5" in English, "1.5" in Indonesian) returns nil instead of silently reading 15.
    private static func groupedDigits(_ text: String, separator: String) -> String? {
        let groups = text.components(separatedBy: separator)
        guard let first = groups.first, !first.isEmpty, groups.allSatisfy({ $0.allSatisfy(isASCIIDigit) }) else {
            return nil
        }
        let laterGroupsAreThousands = groups.dropFirst().allSatisfy { $0.count == digitsPerGroup }
        guard groups.count == 1 || (first.count <= digitsPerGroup && laterGroupsAreThousands) else {
            return nil
        }
        return groups.joined()
    }

    private static func isASCIIDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }
}

//
//  RupiahText.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Reads rupiah amounts written the Indonesian (`1.250.000,00`) or the English way (`1,250,000.00`).
public enum RupiahText {
    /// Locale used to read amounts, independent of the phone's language.
    private static let amountLocale = Locale(identifier: "en_US_POSIX")

    /// Returns the amount in `digits`, or nil when there is none.
    /// - Parameter digits: Digits with `.` and `,` only, without a currency marker.
    public static func decimal(from digits: String) -> Decimal? {
        var cleaned = digits
        while let last = cleaned.last, last == "." || last == "," {
            cleaned.removeLast()
        }
        guard !cleaned.isEmpty else { return nil }

        let hasDot = cleaned.contains(".")
        let hasComma = cleaned.contains(",")
        let normalized: String

        if hasDot && hasComma {
            if let lastDot = cleaned.lastIndex(of: "."), let lastComma = cleaned.lastIndex(of: ",") {
                if lastComma > lastDot {
                    normalized = cleaned
                        .replacingOccurrences(of: ".", with: "")
                        .replacingOccurrences(of: ",", with: ".")
                } else {
                    normalized = cleaned.replacingOccurrences(of: ",", with: "")
                }
            } else {
                normalized = cleaned
            }
        } else if hasDot || hasComma {
            let separator: Character = hasDot ? "." : ","
            let parts = cleaned.split(separator: separator, omittingEmptySubsequences: false)
            let isDecimalSeparator = parts.count == 2 && (parts[1].count == 1 || parts[1].count == 2)

            if isDecimalSeparator {
                normalized = separator == ","
                    ? cleaned.replacingOccurrences(of: ",", with: ".")
                    : cleaned
            } else {
                normalized = cleaned.replacingOccurrences(of: String(separator), with: "")
            }
        } else {
            normalized = cleaned
        }

        return Decimal(string: normalized, locale: amountLocale)
    }
}

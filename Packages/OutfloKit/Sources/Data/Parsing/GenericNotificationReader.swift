//
//  GenericNotificationReader.swift
//  Data
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import Foundation

/// Best-effort reader that extracts amount, direction, label, and promo hints from any bank or e-wallet notification (spec 6.2).
public struct GenericNotificationReader: GenericNotificationReading {
    // MARK: - Constants

    private static let amountLocale = Locale(identifier: "en_US_POSIX")
    private static let amountPattern = #"(?i)\b(IDR|Rp)\.?\s?([0-9][0-9.,]*)"#
    private static let labelStopPunctuation = CharacterSet(charactersIn: ".,;:!?\n\r")
    private static let balanceTrailingCharacters = CharacterSet(charactersIn: " :")

    // MARK: - Initialization

    /// Creates the generic notification reader.
    public init() {}

    // MARK: - GenericNotificationReading

    /// Extracts an amount, direction, label, and promo flag from `text`.
    public func read(_ text: String) -> NotificationSuggestion {
        NotificationSuggestion(
            amount: firstNonBalanceAmount(in: text),
            kind: inferredKind(in: text),
            label: inferredLabel(in: text),
            possiblePromo: matchesAny(GenericReadingRules.promoKeywords, in: text)
        )
    }

    /// Whether `text` contains a currency amount marker; fails open if the pattern cannot compile.
    public func containsAmount(_ text: String) -> Bool {
        guard let amountMarker = try? Regex(IntakeRules.amountMarkerPattern) else { return true }
        return text.contains(amountMarker)
    }

    // MARK: - Amount Parsing

    private func firstNonBalanceAmount(in text: String) -> Decimal? {
        guard let regex = try? NSRegularExpression(pattern: Self.amountPattern) else {
            return nil
        }
        let fullRange = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, range: fullRange)

        for match in matches {
            guard
                let matchRange = Range(match.range, in: text),
                match.numberOfRanges > 2,
                let numberRange = Range(match.range(at: 2), in: text)
            else {
                continue
            }

            let prefix = String(text[..<matchRange.lowerBound])
            if isBalancePrefix(prefix) {
                continue
            }

            if let amount = parseDecimal(from: String(text[numberRange])) {
                return amount
            }
        }
        return nil
    }

    private func isBalancePrefix(_ prefix: String) -> Bool {
        let trimmed = prefix
            .trimmingCharacters(in: Self.balanceTrailingCharacters)
            .lowercased()
        return GenericReadingRules.balancePrefixes.contains { balancePrefix in
            trimmed.hasSuffix(balancePrefix)
        }
    }

    private func parseDecimal(from rawText: String) -> Decimal? {
        var cleaned = rawText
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

        return Decimal(string: normalized, locale: Self.amountLocale)
    }

    // MARK: - Direction & Promo

    private func inferredKind(in text: String) -> CategoryKind? {
        let hasOutgoing = matchesAny(GenericReadingRules.outgoingKeywords, in: text)
        let hasIncoming = matchesAny(GenericReadingRules.incomingKeywords, in: text)

        switch (hasOutgoing, hasIncoming) {
        case (true, false):
            return .expense
        case (false, true):
            return .income
        default:
            return nil
        }
    }

    private func matchesAny(_ keywords: [String], in text: String) -> Bool {
        keywords.contains { firstWholeWordMatch(of: $0, in: text) != nil }
    }

    // MARK: - Label

    private func inferredLabel(in text: String) -> String? {
        var earliestMatch: Range<String.Index>?
        for marker in GenericReadingRules.labelMarkers {
            guard let range = firstWholeWordMatch(of: marker, in: text) else { continue }
            if let current = earliestMatch {
                if range.lowerBound < current.lowerBound {
                    earliestMatch = range
                }
            } else {
                earliestMatch = range
            }
        }

        guard let markerRange = earliestMatch else { return nil }
        let trailing = String(text[markerRange.upperBound...])
        var endIndex = trailing.endIndex

        if let punctuationRange = trailing.rangeOfCharacter(from: Self.labelStopPunctuation) {
            endIndex = min(endIndex, punctuationRange.lowerBound)
        }

        if let amountRegex = try? NSRegularExpression(pattern: Self.amountPattern) {
            let fullRange = NSRange(trailing.startIndex..<trailing.endIndex, in: trailing)
            if
                let match = amountRegex.firstMatch(in: trailing, range: fullRange),
                let amountRange = Range(match.range, in: trailing)
            {
                endIndex = min(endIndex, amountRange.lowerBound)
            }
        }

        let candidate = trailing[..<endIndex].trimmingCharacters(in: .whitespacesAndNewlines)
        return candidate.isEmpty ? nil : candidate
    }

    // MARK: - Whole-Word Matching

    private func firstWholeWordMatch(of keyword: String, in text: String) -> Range<String.Index>? {
        let escaped = NSRegularExpression.escapedPattern(for: keyword)
        let pattern = #"(?<![\p{L}\p{N}])"# + escaped + #"(?![\p{L}\p{N}])"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
            return nil
        }
        let fullRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: fullRange) else {
            return nil
        }
        return Range(match.range, in: text)
    }
}

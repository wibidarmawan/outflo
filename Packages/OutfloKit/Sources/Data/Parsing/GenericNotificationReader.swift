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
            possiblePromo: KeywordText.containsAny(GenericReadingRules.promoKeywords, in: text)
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

            if let amount = RupiahText.decimal(from: String(text[numberRange])) {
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

    // MARK: - Direction & Promo

    private func inferredKind(in text: String) -> CategoryKind? {
        let hasOutgoing = KeywordText.containsAny(GenericReadingRules.outgoingKeywords, in: text)
        let hasIncoming = KeywordText.containsAny(GenericReadingRules.incomingKeywords, in: text)

        switch (hasOutgoing, hasIncoming) {
        case (true, false):
            return .expense
        case (false, true):
            return .income
        default:
            return nil
        }
    }

    // MARK: - Label

    private func inferredLabel(in text: String) -> String? {
        var earliestMatch: Range<String.Index>?
        for marker in GenericReadingRules.labelMarkers {
            guard let range = KeywordText.range(of: marker, in: text) else { continue }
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
}

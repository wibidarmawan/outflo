//
//  BCANotificationParser.swift
//  Data
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

/// Reads myBCA "Financial Diary" bodies such as "You spent IDR 31,000.00 at Food & Beverage." (spec 7.3).
public struct BCANotificationParser: NotificationParsing {
    /// Locale used to read amounts, independent of the phone's language.
    private static let amountLocale = Locale(identifier: "en_US_POSIX")
    private static let thousandsSeparator = ","

    /// Creates the parser.
    public init() {}

    /// Returns the amount and myBCA category, or `.unrecognized` when the body has another shape.
    public func parse(body: String) -> NotificationParseOutcome {
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        let spendingPattern = #/^You spent IDR ([0-9][0-9,]*(?:\.[0-9]{1,2})?) at (.+?)\.?$/#
        guard let match = trimmedBody.wholeMatch(of: spendingPattern) else {
            return .unrecognized
        }
        let digits = match.output.1.replacingOccurrences(of: Self.thousandsSeparator, with: "")
        guard let amount = Decimal(string: digits, locale: Self.amountLocale) else {
            return .unrecognized
        }
        return .transaction(amount: amount, categoryName: String(match.output.2))
    }

    /// Whether `text` holds "IDR" or "Rp" followed by a digit.
    /// If the marker pattern cannot be compiled, answers true so the notification is kept for review, not dropped.
    public func containsAmount(_ text: String) -> Bool {
        guard let amountMarker = try? Regex(IntakeRules.amountMarkerPattern) else {
            return true
        }
        return text.contains(amountMarker)
    }
}

//
//  BCANotificationParser.swift
//  Data
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

/// Reads myBCA "Financial Diary" bodies such as "You spent IDR 31,000.00 at Food & Beverage." and "You received IDR 11,000,000.00 from SENDER." (spec 7.3).
public struct BCANotificationParser: BankNotificationParser {
    /// The app myBCA notifications come from.
    public let appName = IntakeRules.bcaAppName

    /// Locale used to read amounts, independent of the phone's language.
    private static let amountLocale = Locale(identifier: "en_US_POSIX")
    private static let thousandsSeparator = ","
    private static var spendingPattern: Regex<(Substring, Substring, Substring)> {
        #/^You spent IDR ([0-9][0-9,]*(?:\.[0-9]{1,2})?) at (.+?)\.?$/#
    }
    private static var incomePattern: Regex<(Substring, Substring, Substring, Substring?)> {
        #/^You received IDR ([0-9][0-9,]*(?:\.[0-9]{1,2})?) from (.+?)(?: at (.+?) category)?\.?$/#
    }

    /// Creates the parser.
    public init() {}

    /// Whether `title` is myBCA's "Financial Diary" title.
    public func recognizes(title: String) -> Bool {
        title == IntakeRules.transactionTitle
    }

    /// Returns the kind, amount, label (category or sender) and optional source category, or `.unrecognized` when the body has another shape.
    public func parse(body: String) -> NotificationParseOutcome {
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if let match = trimmedBody.wholeMatch(of: Self.spendingPattern) {
            return outcome(kind: .expense, amountText: match.output.1, label: match.output.2, sourceCategory: nil)
        }
        if let match = trimmedBody.wholeMatch(of: Self.incomePattern) {
            return outcome(
                kind: .income,
                amountText: match.output.1,
                label: match.output.2,
                sourceCategory: match.output.3.map(String.init)
            )
        }
        return .unrecognized
    }

    private func outcome(
        kind: CategoryKind,
        amountText: Substring,
        label: Substring,
        sourceCategory: String?
    ) -> NotificationParseOutcome {
        let digits = amountText.replacingOccurrences(of: Self.thousandsSeparator, with: "")
        guard let amount = Decimal(string: digits, locale: Self.amountLocale) else {
            return .unrecognized
        }
        return .transaction(kind: kind, amount: amount, label: String(label), sourceCategory: sourceCategory)
    }
}

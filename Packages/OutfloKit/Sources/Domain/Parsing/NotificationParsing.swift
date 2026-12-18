//
//  NotificationParsing.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// A notification as the Shortcuts automation passes it in.
public struct IncomingNotification: Equatable, Sendable {
    public let title: String
    public let body: String
    public let date: Date

    /// Creates a notification.
    public init(title: String, body: String, date: Date) {
        self.title = title
        self.body = body
        self.date = date
    }
}

/// What the parser read from a notification body.
public enum NotificationParseOutcome: Equatable, Sendable {
    case transaction(amount: Decimal, categoryName: String)
    case unrecognized
}

/// Reads amounts and categories out of notification text.
public protocol NotificationParsing: Sendable {
    /// Parses a "Financial Diary" body.
    func parse(body: String) -> NotificationParseOutcome
    /// Whether `text` holds an amount marker such as "IDR 5" or "Rp 5".
    func containsAmount(_ text: String) -> Bool
}

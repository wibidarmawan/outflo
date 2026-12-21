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
    /// The name of the app that posted the notification, when Shortcuts supplied it.
    public let appName: String?

    /// Creates a notification.
    public init(title: String, body: String, date: Date, appName: String? = nil) {
        self.title = title
        self.body = body
        self.date = date
        self.appName = appName
    }
}

/// What the parser read from a notification body.
public enum NotificationParseOutcome: Equatable, Sendable {
    /// `label` is the myBCA category for spending and the sender for income.
    /// `sourceCategory` is the bank's own category when `label` holds something else (such as a sender).
    case transaction(kind: CategoryKind, amount: Decimal, label: String, sourceCategory: String? = nil)
    case unrecognized
}

/// Reads amounts, kinds and labels out of one bank's notification text.
public protocol BankNotificationParser: Sendable {
    /// The app this bank's notifications come from.
    var appName: String { get }
    /// Whether this parser recognizes notifications with `title`.
    func recognizes(title: String) -> Bool
    /// Parses a notification body from this bank.
    func parse(body: String) -> NotificationParseOutcome
}

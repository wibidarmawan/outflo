//
//  Transaction.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// One spending record, from a notification or entered by hand.
public struct Transaction: Equatable, Identifiable, Sendable {
    public let id: UUID
    /// The amount in rupiah; nil only when the notification format was not recognized.
    public var amount: Decimal?
    /// When the transaction happened (the notification date for notifications).
    public var date: Date
    public var categoryID: UUID?
    /// A free-text note from the owner, e.g. what the money was for.
    public var note: String?
    public var status: TransactionStatus
    public let source: TransactionSource
    public var parseResult: ParseResult
    /// The original notification body, kept verbatim; nil for manual entries.
    public let rawText: String?
    /// True when the same text arrived within the duplicate window.
    public var possibleDuplicate: Bool
    public let createdAt: Date

    /// Creates a transaction.
    public init(
        id: UUID = UUID(),
        amount: Decimal?,
        date: Date,
        categoryID: UUID? = nil,
        note: String? = nil,
        status: TransactionStatus,
        source: TransactionSource,
        parseResult: ParseResult,
        rawText: String? = nil,
        possibleDuplicate: Bool = false,
        createdAt: Date
    ) {
        self.id = id
        self.amount = amount
        self.date = date
        self.categoryID = categoryID
        self.note = note
        self.status = status
        self.source = source
        self.parseResult = parseResult
        self.rawText = rawText
        self.possibleDuplicate = possibleDuplicate
        self.createdAt = createdAt
    }
}

// MARK: - Review rules

public extension Transaction {
    /// True when it has an amount, so Confirm (a tap, a swipe or the form) may mark it confirmed.
    var canBeConfirmed: Bool {
        amount != nil
    }

    /// True for a pending, recognized transaction with an amount: what Confirm All confirms (spec 7.6).
    var canBeConfirmedInBulk: Bool {
        status == .pending && parseResult == .ok && canBeConfirmed
    }
}

/// Whether the owner has reviewed a transaction.
public enum TransactionStatus: String, Sendable {
    case pending, confirmed
}

/// Where a transaction came from.
public enum TransactionSource: String, Sendable {
    case notification, manual
}

/// Whether the notification text matched the known format.
public enum ParseResult: String, Sendable {
    case ok, unrecognized
}

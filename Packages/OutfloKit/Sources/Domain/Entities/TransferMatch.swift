//
//  TransferMatch.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Thresholds for pairing an outgoing expense notification with an incoming income notification.
public enum TransferRules {
    /// Maximum time gap in seconds between the two notifications for them to qualify as a transfer.
    public static let matchWindow: TimeInterval = 600
    /// Maximum transfer fee (outgoing minus incoming) in rupiah that still qualifies as a match.
    public static let feeTolerance: Decimal = 10_000
}

/// Identifies a candidate transfer match by its outgoing and incoming transaction IDs.
public struct TransferPair: Hashable, Sendable {
    /// ID of the outgoing expense transaction.
    public let outgoingID: UUID
    /// ID of the incoming income transaction.
    public let incomingID: UUID

    /// Creates a transfer pair identifier.
    public init(outgoingID: UUID, incomingID: UUID) {
        self.outgoingID = outgoingID
        self.incomingID = incomingID
    }
}

/// A paired outgoing expense and incoming income that look like one transfer between two wallets.
public struct TransferMatch: Equatable, Identifiable, Sendable {
    /// The pending outgoing expense notification.
    public let outgoing: Transaction
    /// The pending incoming income notification.
    public let incoming: Transaction

    /// Stable identifier combining both transaction IDs.
    public var id: TransferPair {
        TransferPair(outgoingID: outgoing.id, incomingID: incoming.id)
    }

    /// Difference between outgoing and incoming amounts, representing the transfer fee.
    public var fee: Decimal {
        (outgoing.amount ?? 0) - (incoming.amount ?? 0)
    }

    /// Creates a transfer match from its outgoing and incoming transactions.
    public init(outgoing: Transaction, incoming: Transaction) {
        self.outgoing = outgoing
        self.incoming = incoming
    }
}

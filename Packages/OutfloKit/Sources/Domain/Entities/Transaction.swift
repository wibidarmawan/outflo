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
    /// What the money did; nil only for a notification whose kind could not be read.
    public var kind: TransactionKind?
    /// The wallet the money moved in or out of; the source wallet of a transfer.
    public var walletID: UUID?
    /// The receiving wallet of a transfer; nil for every other kind.
    public var destinationWalletID: UUID?
    /// A short merchant or sender label, e.g. who sent the money.
    public var label: String?
    /// True while the category was picked by the app, not the owner.
    public var categoryGuessed: Bool
    /// True when the notification looks like a promo rather than a payment.
    public var possiblePromo: Bool
    /// The other side's original notification text, set when two notifications are merged.
    public var counterpartRawText: String?
    /// The bank's second notification text about this same payment, kept verbatim; nil when only one arrived.
    public var pairedRawText: String?
    /// The date of the notification in `pairedRawText`.
    public var pairedDate: Date?
    /// The money owed item this transfer lends to or gets back from; the transfer then has one wallet only.
    public var moneyOwedID: UUID?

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
        createdAt: Date,
        kind: TransactionKind? = .expense,
        walletID: UUID? = nil,
        destinationWalletID: UUID? = nil,
        label: String? = nil,
        categoryGuessed: Bool = false,
        possiblePromo: Bool = false,
        counterpartRawText: String? = nil,
        pairedRawText: String? = nil,
        pairedDate: Date? = nil,
        moneyOwedID: UUID? = nil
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
        self.kind = kind
        self.walletID = walletID
        self.destinationWalletID = destinationWalletID
        self.label = label
        self.categoryGuessed = categoryGuessed
        self.possiblePromo = possiblePromo
        self.counterpartRawText = counterpartRawText
        self.pairedRawText = pairedRawText
        self.pairedDate = pairedDate
        self.moneyOwedID = moneyOwedID
    }
}

// MARK: - Review rules

public extension Transaction {
    /// True when it has an amount and a kind, so Confirm (a tap, a swipe or the form) may mark it confirmed.
    var canBeConfirmed: Bool {
        amount != nil && kind != nil
    }

    /// True for a pending, recognized transaction with an amount: what Confirm All confirms (spec 7.6).
    var canBeConfirmedInBulk: Bool {
        status == .pending && parseResult == .ok && canBeConfirmed
    }

    /// False for an adjustment, which can only be deleted (spec 6.6); every other kind opens the form.
    var canBeEdited: Bool {
        kind != .adjustment
    }

    /// True when a wallet it needs is unknown; a repayment has only the receiving one.
    var isMissingWallet: Bool {
        walletID == nil && !(moneyOwedID != nil && destinationWalletID != nil)
    }

    /// True for an expense labeled as an account transfer, which may be a transfer between own wallets.
    var isOwnTransferCandidate: Bool {
        guard kind == .expense, let label else { return false }
        return label.trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare(CategoryPresets.bcaTransferLabel) == .orderedSame
    }
}

// MARK: - Counting and balance rules

public extension Transaction {
    /// True when it counts toward Summary and balances: it has an amount and a kind, and is recognized or confirmed.
    var isCounted: Bool {
        amount != nil && kind != nil && (parseResult == .ok || status == .confirmed)
    }

    /// How this transaction changes the balance of the wallet `walletID`; 0 when it is not counted or not involved.
    /// - Parameter walletID: The wallet whose balance is being computed.
    func balanceEffect(on walletID: UUID) -> Decimal {
        guard isCounted, let amount, let kind else { return 0 }
        switch kind {
        case .expense: return self.walletID == walletID ? -amount : 0
        case .income, .adjustment: return self.walletID == walletID ? amount : 0
        case .transfer:
            if self.walletID == walletID { return -amount }
            return destinationWalletID == walletID ? amount : 0
        }
    }
}

// MARK: - Money owed rules

public extension Transaction {
    /// How this transaction changes what is owed on the item `id`: up when lent, down when returned, else 0.
    func moneyOwedEffect(on id: UUID) -> Decimal {
        guard moneyOwedID == id, kind == .transfer, let amount else { return 0 }
        return walletID != nil ? amount : -amount
    }
}

// MARK: - Converting kinds

public extension Transaction {
    /// This transaction as `newKind`, moving wallets and clearing the category as the new kind requires.
    ///
    /// Returns `self` when the kind is unchanged or either side is an adjustment.
    /// - Parameter newKind: The kind to convert to.
    func convertingKind(to newKind: TransactionKind) -> Transaction {
        guard kind != newKind, kind != .adjustment, newKind != .adjustment else { return self }
        var converted = self
        converted.kind = newKind
        converted.categoryID = nil
        converted.categoryGuessed = false
        switch (kind, newKind) {
        case (.transfer, .income):
            converted.walletID = destinationWalletID ?? (moneyOwedID == nil ? nil : walletID)
            converted.destinationWalletID = nil
        case (.income, .transfer):
            converted.walletID = nil
            converted.destinationWalletID = walletID
        case (.transfer, _):
            // A loan or repayment has one wallet only; keep whichever it is.
            converted.walletID = walletID ?? destinationWalletID
            converted.destinationWalletID = nil
        default:
            converted.destinationWalletID = nil
        }
        if newKind != .transfer {
            converted.moneyOwedID = nil
        }
        return converted
    }
}

/// What a transaction does to money.
public enum TransactionKind: String, Sendable {
    case expense, income, transfer, adjustment

    /// The kind of category this kind of transaction uses; nil for transfers and adjustments.
    public var categoryKind: CategoryKind? {
        switch self {
        case .expense: .expense
        case .income: .income
        case .transfer, .adjustment: nil
        }
    }
}

/// Whether the owner has reviewed a transaction.
public enum TransactionStatus: String, Sendable {
    case pending, confirmed
}

/// Where a transaction came from.
public enum TransactionSource: String, Sendable {
    case notification, manual, scan
}

/// Whether the notification text matched the known format.
public enum ParseResult: String, Sendable {
    case ok, unrecognized
}

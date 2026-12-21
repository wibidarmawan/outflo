//
//  GenericReading.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Best-effort fields extracted from an unrecognized notification.
public struct NotificationSuggestion: Equatable, Sendable {
    /// The first non-balance amount found in the notification text.
    public let amount: Decimal?
    /// The inferred transaction direction when keywords point one way.
    public let kind: CategoryKind?
    /// The inferred counterparty or merchant label after a marker word.
    public let label: String?
    /// Whether the notification text contains promotional keywords.
    public let possiblePromo: Bool

    /// Creates a notification suggestion.
    public init(
        amount: Decimal? = nil,
        kind: CategoryKind? = nil,
        label: String? = nil,
        possiblePromo: Bool = false
    ) {
        self.amount = amount
        self.kind = kind
        self.label = label
        self.possiblePromo = possiblePromo
    }
}

/// Reads best-effort transaction suggestions out of arbitrary notification text.
public protocol GenericNotificationReading: Sendable {
    /// Extracts an amount, direction, label, and promo flag from `text`.
    func read(_ text: String) -> NotificationSuggestion
    /// Whether `text` contains a currency amount marker.
    func containsAmount(_ text: String) -> Bool
}

/// Keyword lists used by the generic notification reader (spec 6.2).
public enum GenericReadingRules {
    /// Whole-word keywords that indicate outgoing money.
    public static let outgoingKeywords = [
        "spent", "paid", "payment", "purchase", "debit", "debited", "sent",
        "transfer to", "withdraw", "pembayaran", "bayar", "keluar",
        "terkirim", "tarik", "transfer ke", "ke rekening",
    ]

    /// Whole-word keywords that indicate incoming money.
    public static let incomingKeywords = [
        "received", "credited", "incoming", "deposit", "refund", "cashback",
        "top up berhasil", "diterima", "masuk", "dari", "dana masuk", "terima",
    ]

    /// Prefixes right before an amount that mark a running balance rather than a transaction amount.
    public static let balancePrefixes = [
        "saldo", "sisa saldo", "balance", "available balance",
    ]

    /// Whole-word keywords that suggest promotional or marketing text.
    public static let promoKeywords = [
        "promo", "voucher", "diskon", "discount", "hingga", "up to", "s.d.",
        "s/d", "dapatkan", "hemat", "gratis", "free", "kode promo", "min. transaksi",
    ]

    /// Whole-word markers that introduce a counterparty or merchant label.
    public static let labelMarkers = [
        "at", "from", "to", "dari", "ke",
    ]
}

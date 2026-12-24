//
//  PaymentPair.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Two notifications the bank sent about one payment: the recognized one names the category, the other the merchant.
struct PaymentPair {
    // MARK: - Properties

    private let first: Transaction
    private let second: Transaction
    /// The side the bank parser recognized, which holds the bank's category.
    private let recognized: Transaction
    /// The side only the generic reader could read, which holds the merchant.
    private let detail: Transaction

    // MARK: - Initialization

    /// Creates a pair, or nil when the two don't describe one payment.
    /// - Parameters:
    ///   - first: The stored transaction.
    ///   - second: The transaction read from the notification that just arrived.
    init?(first: Transaction, second: Transaction) {
        guard first.canBePaired, second.canBePaired,
              first.parseResult != second.parseResult,
              first.amount == second.amount,
              first.walletID == second.walletID,
              abs(first.date.timeIntervalSince(second.date)) <= IntakeRules.paymentPairWindow
        else {
            return nil
        }
        self.first = first
        self.second = second
        (recognized, detail) = first.parseResult == .ok ? (first, second) : (second, first)
    }

    // MARK: - Merging

    /// The stored transaction completed with the other notification; its id, date and `rawText` stay.
    var merged: Transaction {
        var merged = first
        merged.parseResult = .ok
        merged.label = recognized.label
        merged.categoryID = categorySide.categoryID
        merged.categoryGuessed = categorySide.categoryGuessed
        merged.note = ReceiptNote.combined(existing: first.note, store: detail.label, note: nil)
        merged.possibleDuplicate = first.possibleDuplicate || second.possibleDuplicate
        merged.pairedRawText = second.rawText
        merged.pairedDate = second.date
        return merged
    }

    /// The recognized side, unless only the detail side has a category that wasn't guessed.
    private var categorySide: Transaction {
        let needsBetterCategory = recognized.categoryID == nil || recognized.categoryGuessed
        let detailIsSure = detail.categoryID != nil && !detail.categoryGuessed
        return needsBetterCategory && detailIsSure ? detail : recognized
    }
}

// MARK: - Editing during a merge

extension Transaction {
    /// This edited copy with what `stored` gained from a merge after the copy was opened; the owner's own edits stay.
    /// - Parameter stored: The transaction as it is now.
    func keepingMerge(from stored: Transaction) -> Transaction {
        guard pairedRawText == nil, stored.pairedRawText != nil else { return self }
        var kept = self
        kept.pairedRawText = stored.pairedRawText
        kept.pairedDate = stored.pairedDate
        kept.parseResult = stored.parseResult
        kept.label = stored.label
        kept.possibleDuplicate = stored.possibleDuplicate
        kept.note = note ?? stored.note
        if kind == stored.kind, categoryID == nil || categoryGuessed {
            kept.categoryID = stored.categoryID
            kept.categoryGuessed = stored.categoryGuessed
        }
        return kept
    }
}

// MARK: - Pairing rules

private extension Transaction {
    /// True for a pending expense notification with an amount and a wallet that isn't a promo or already merged.
    var canBePaired: Bool {
        source == .notification && status == .pending && kind == .expense
            && amount != nil && walletID != nil && !possiblePromo
            && pairedRawText == nil && counterpartRawText == nil
    }
}

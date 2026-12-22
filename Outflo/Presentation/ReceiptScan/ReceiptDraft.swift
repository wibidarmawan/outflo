//
//  ReceiptDraft.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation

/// A scanned receipt on its way into the transaction form. It lives in memory only.
struct ReceiptDraft: Equatable {
    /// What could be read from the receipt.
    let suggestion: ReceiptSuggestion
    /// The receipt's first page, shown for checking and never stored.
    let imageData: Data
}

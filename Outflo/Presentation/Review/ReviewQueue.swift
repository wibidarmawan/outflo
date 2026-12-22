//
//  ReviewQueue.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation

/// What Review shows at one moment, so the screen can move from one queue to the next in a single step.
struct ReviewQueue: Equatable {
    // MARK: - Properties

    /// Suggested transfers, shown first.
    var matches: [TransferMatch] = []
    /// The regular pending transactions, in Review order.
    var rows: [Domain.Transaction] = []
    /// Possible promos, shown in the collapsed group.
    var promoRows: [Domain.Transaction] = []

    // MARK: - Derived

    /// True when nothing waits for the owner.
    var isEmpty: Bool {
        matches.isEmpty && rows.isEmpty && promoRows.isEmpty
    }

    /// True while the transaction `id` still waits, on its own or in a transfer match.
    func contains(_ id: UUID) -> Bool {
        rows.contains { $0.id == id }
            || promoRows.contains { $0.id == id }
            || matches.contains { $0.outgoing.id == id || $0.incoming.id == id }
    }
}

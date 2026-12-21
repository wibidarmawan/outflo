//
//  DismissTransferMatch.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Records a suggested transfer match as dismissed so it is not offered again.
public struct DismissTransferMatch: Sendable {
    private let dismissals: any TransferDismissalRepository

    /// Creates the use case.
    public init(dismissals: any TransferDismissalRepository) {
        self.dismissals = dismissals
    }

    /// Dismisses `match`.
    public func callAsFunction(_ match: TransferMatch) {
        dismissals.dismiss(match.id)
    }
}

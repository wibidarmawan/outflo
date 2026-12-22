//
//  ReviewQueueTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct ReviewQueueTests {
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    private func transaction(_ kind: TransactionKind, amount: Decimal) -> Domain.Transaction {
        Domain.Transaction(
            amount: amount, date: date, status: .pending, source: .notification, parseResult: .ok, createdAt: date, kind: kind
        )
    }

    @Test func containsFindsARowInEveryGroup() {
        let row = transaction(.expense, amount: 64_200)
        let promo = transaction(.income, amount: 5_000)
        let outgoing = transaction(.expense, amount: 201_000)
        let incoming = transaction(.income, amount: 200_000)
        let queue = ReviewQueue(
            matches: [TransferMatch(outgoing: outgoing, incoming: incoming)],
            rows: [row],
            promoRows: [promo]
        )

        #expect(!queue.isEmpty)
        for waiting in [row, promo, outgoing, incoming] {
            #expect(queue.contains(waiting.id))
        }
        #expect(!queue.contains(UUID()))
    }

    @Test func emptyQueueHoldsNothing() {
        #expect(ReviewQueue().isEmpty)
        #expect(!ReviewQueue().contains(UUID()))
    }
}

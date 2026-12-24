//
//  ReviewEntryTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Testing
@testable import Outflo

/// Pins what the row that opens Review says, and when there is none.
@MainActor
@Suite struct ReviewEntryTests {
    @Test func waitingRowsComeBeforePromos() {
        #expect(ReviewEntry(ReviewCounts(waiting: 3, promos: 2)) == .waiting(3))
    }

    @Test func promosAloneStillShow() {
        #expect(ReviewEntry(ReviewCounts(waiting: 0, promos: 2)) == .promos(2))
    }

    @Test func nothingPendingShowsNoRow() {
        #expect(ReviewEntry(ReviewCounts()) == nil)
    }
}

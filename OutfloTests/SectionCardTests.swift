//
//  SectionCardTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Testing
@testable import Outflo

@MainActor
@Suite struct SectionCardTests {
    @Test func itemsEndACardWithNothingBelowThem() {
        #expect(SectionCardEnd(canFold: false, settledCount: 0, showsSettled: false) == .items)
    }

    @Test func theFoldingRowEndsALongListOpenOrNot() {
        #expect(SectionCardEnd(canFold: true, settledCount: 0, showsSettled: false) == .showAll)
    }

    @Test func paidOffEndsTheCard() {
        #expect(SectionCardEnd(canFold: false, settledCount: 2, showsSettled: false) == .settledLabel)
        #expect(SectionCardEnd(canFold: true, settledCount: 2, showsSettled: false) == .settledLabel)
        #expect(SectionCardEnd(canFold: true, settledCount: 2, showsSettled: true) == .settledItems)
    }

    /// The group stays open in memory after its last item is deleted.
    @Test func anOpenPaidOffGroupWithoutItemsDoesNotEndTheCard() {
        #expect(SectionCardEnd(canFold: false, settledCount: 0, showsSettled: true) == .items)
    }

    @Test func onlyTheLastRowIsRoundedAtTheBottom() {
        #expect(SectionCardPosition(isLast: true) == .bottom)
        #expect(SectionCardPosition(isLast: false) == .middle)
    }
}

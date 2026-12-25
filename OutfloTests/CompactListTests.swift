//
//  CompactListTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Testing
@testable import Outflo

@MainActor
@Suite struct CompactListTests {
    /// Folding away a single item would only trade it for the row that shows it.
    @Test(arguments: [(0, 0), (1, 0), (3, 0), (4, 0), (3, 3), (4, 4), (5, 4), (5, 5), (6, 5)])
    func shortListsShowEverything(_ total: Int, _ overdue: Int) {
        #expect(CompactList.collapsedCount(total: total, overdue: overdue) == nil)
    }

    @Test(arguments: [(5, 0, 3), (5, 3, 3), (6, 4, 4), (8, 2, 3), (8, 5, 5)])
    func longListsShowTheTopThreeOrEveryOverdueOne(_ total: Int, _ overdue: Int, _ expected: Int) {
        #expect(CompactList.collapsedCount(total: total, overdue: overdue) == expected)
    }
}

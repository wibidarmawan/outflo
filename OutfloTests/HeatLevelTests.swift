//
//  HeatLevelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation
import Testing
@testable import Outflo

/// Pins how a calendar day's total becomes one of the five colors (redesign spec, section 6.1).
@MainActor
@Suite struct HeatLevelTests {
    @Test func thresholds() {
        let expected: [(total: Decimal, level: HeatLevel)] = [
            (59, .one), (60, .two),
            (109, .two), (110, .three),
            (169, .three), (170, .four),
            (229, .four), (230, .five),
        ]
        for entry in expected {
            #expect(HeatLevel(total: entry.total, average: 100) == entry.level, "\(entry.total)")
        }
    }

    @Test func zeroHasNoLevel() {
        #expect(HeatLevel(total: 0, average: 100) == nil)
        #expect(HeatLevel(total: 0, average: 0) == nil)
    }

    @Test func zeroAverageIsLowest() {
        #expect(HeatLevel(total: 100, average: 0) == .one)
    }

    @Test func outlierKeepsSmallDaysVisible() {
        #expect(HeatLevel(total: 20_000, average: 350_000) == .one)
    }
}

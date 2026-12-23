//
//  SummaryMotionTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Testing
@testable import Outflo

/// Pins how the daily bars grow one after another, which month step may animate, and where the kind sweep starts.
@MainActor
@Suite struct SummaryMotionTests {
    private static let dayCount = 31

    private func growth(at progress: Double) -> [Double] {
        (0..<Self.dayCount).map { SummaryMotion.barGrowth(dayIndex: $0, dayCount: Self.dayCount, progress: progress) }
    }

    @Test func barsStartFlatAndEndFull() {
        #expect(growth(at: 0).allSatisfy { $0 == 0 })
        #expect(growth(at: 1).allSatisfy { $0 == 1 })
    }

    @Test func earlierDaysGrowFirst() throws {
        let halfway = growth(at: 0.5)
        #expect(try #require(halfway.first) > (try #require(halfway.last)))
        #expect(halfway == halfway.sorted(by: >))
    }

    @Test func growthStaysWithinBounds() {
        for progress in [-0.2, 0, 0.1, 0.37, 0.8, 0.999, 1, 1.2] {
            #expect(growth(at: progress).allSatisfy { (0...1).contains($0) }, "\(progress)")
        }
    }

    @Test func onlyTheNewestMonthStepCanBeEnded() {
        let step = MonthStep()
        let older = step.begin(forward: false)
        let newer = step.begin(forward: true)

        step.finish(older)
        #expect(step.isPending)
        #expect(step.isForward)

        step.finish(newer)
        #expect(!step.isPending)
    }

    @Test func kindSweepStartsOnTheSideOfTheTappedTab() {
        let lastColumn = MonthGrid.columnCount - 1
        #expect(SummaryMotion.sweepOrder(row: 0, column: 0, kind: .expense) == 0)
        #expect(SummaryMotion.sweepOrder(row: 0, column: lastColumn, kind: .income) == 0)
        #expect(SummaryMotion.sweepOrder(row: 2, column: 1, kind: .expense) == 3)
        #expect(SummaryMotion.sweepOrder(row: 2, column: lastColumn - 1, kind: .income) == 3)
    }

    @Test func singleBarGrowsToo() {
        #expect(SummaryMotion.barGrowth(dayIndex: 0, dayCount: 1, progress: 0) == 0)
        #expect(SummaryMotion.barGrowth(dayIndex: 0, dayCount: 1, progress: 1) == 1)
    }
}

//
//  HeatLevel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// How large a calendar day's total is, from the smallest amounts to the largest.
enum HeatLevel: Int, CaseIterable, Sendable {
    case one = 1, two, three, four, five

    /// Each level's upper limit, in tenths of the month's average per day; anything above the last is `five`.
    private static let upperLimits: [(level: HeatLevel, tenthsOfAverage: Decimal)] = [
        (.one, 6), (.two, 11), (.three, 17), (.four, 23),
    ]
    private static let tenthsPerAverage: Decimal = 10

    /// Creates the level of a day compared with the month's average per day; nil when the day has no total.
    init?(total: Decimal, average: Decimal) {
        guard total > 0 else {
            return nil
        }
        guard average > 0 else {
            self = .one
            return
        }
        // Multiplied instead of divided, so a day exactly on a limit is never rounded to the wrong side.
        let match = Self.upperLimits.first { total * Self.tenthsPerAverage < average * $0.tenthsOfAverage }
        self = match?.level ?? .five
    }
}

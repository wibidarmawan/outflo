//
//  MoneyOwedOverview.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// All money owed to the owner, ready to list.
public struct MoneyOwedOverview: Equatable, Sendable {
    /// Items with something still owed: the earliest return date first, then the ones without a date.
    public let active: [MoneyOwed]
    /// Items that are fully paid back: the latest return date first, then the ones without a date.
    public let settled: [MoneyOwed]
    /// What is still owed on every active item.
    public let total: Decimal

    /// Nothing owed, now or before.
    public static let empty = MoneyOwedOverview(active: [], settled: [], total: 0)

    /// Creates an overview.
    public init(active: [MoneyOwed], settled: [MoneyOwed], total: Decimal) {
        self.active = active
        self.settled = settled
        self.total = total
    }

    /// Each item's name by its id, active and settled.
    public var namesByID: [UUID: String] {
        Dictionary((active + settled).map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
    }

    /// True when there are neither active nor settled items.
    public var isEmpty: Bool {
        active.isEmpty && settled.isEmpty
    }
}

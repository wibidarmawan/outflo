//
//  GetMoneyOwed.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Lists all money owed to the owner in the order to look at it, with its total.
public struct GetMoneyOwed: Sendable {
    private let moneyOwed: any MoneyOwedRepository
    private let calendar: Calendar

    /// Creates the use case.
    /// - Parameter calendar: decides which items are due on the same day.
    public init(moneyOwed: any MoneyOwedRepository, calendar: Calendar) {
        self.moneyOwed = moneyOwed
        self.calendar = calendar
    }

    /// Returns the active items by return date and the settled ones newest first; items without a date come last in both.
    public func callAsFunction() async throws -> MoneyOwedOverview {
        let all = try await moneyOwed.all()
        let active = all.filter { !$0.isSettled }
        return MoneyOwedOverview(
            active: active.sorted { precedes($0, $1, by: <) },
            settled: all.filter(\.isSettled).sorted { precedes($0, $1, by: >) },
            total: active.reduce(0) { $0 + $1.remainingAmount }
        )
    }

    /// Compares return days with `isEarlier`, then names ignoring case, then when they were added, so twins never swap places.
    private func precedes(_ lhs: MoneyOwed, _ rhs: MoneyOwed, by isEarlier: (Date, Date) -> Bool) -> Bool {
        let lhsDay = lhs.dueDate.map(calendar.startOfDay)
        let rhsDay = rhs.dueDate.map(calendar.startOfDay)
        guard lhsDay == rhsDay else {
            guard let lhsDay, let rhsDay else {
                return lhsDay != nil
            }
            return isEarlier(lhsDay, rhsDay)
        }
        switch lhs.name.caseInsensitiveCompare(rhs.name) {
        case .orderedAscending: return true
        case .orderedDescending: return false
        case .orderedSame: return lhs.createdAt < rhs.createdAt
        }
    }
}

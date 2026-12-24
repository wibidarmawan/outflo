//
//  GetDebts.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Lists every debt in the order the owner should look at them, with their total.
public struct GetDebts: Sendable {
    private let debts: any DebtRepository
    private let calendar: Calendar

    /// Creates the use case.
    /// - Parameter calendar: decides which debts are due on the same day.
    public init(debts: any DebtRepository, calendar: Calendar) {
        self.debts = debts
        self.calendar = calendar
    }

    /// Returns the active debts by due date and the paid-off ones newest first; debts due together go by name.
    public func callAsFunction() async throws -> DebtOverview {
        let all = try await debts.all()
        let active = all.filter { !$0.isPaidOff }
        return DebtOverview(
            active: active.sorted { precedes($0, $1, by: <) },
            paidOff: all.filter(\.isPaidOff).sorted { precedes($0, $1, by: >) },
            total: active.reduce(0) { $0 + $1.remainingAmount }
        )
    }

    /// Compares due days with `isEarlier`, then names ignoring case, then when they were added, so twins never swap places.
    private func precedes(_ lhs: Debt, _ rhs: Debt, by isEarlier: (Date, Date) -> Bool) -> Bool {
        let lhsDay = calendar.startOfDay(for: lhs.dueDate)
        let rhsDay = calendar.startOfDay(for: rhs.dueDate)
        guard lhsDay == rhsDay else {
            return isEarlier(lhsDay, rhsDay)
        }
        switch lhs.name.caseInsensitiveCompare(rhs.name) {
        case .orderedAscending: return true
        case .orderedDescending: return false
        case .orderedSame: return lhs.createdAt < rhs.createdAt
        }
    }
}

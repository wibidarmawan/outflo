//
//  GetMonthlySummary.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Builds the Summary tab's numbers for one month (spec 7.4, 6.1).
public struct GetMonthlySummary: Sendable {
    /// Decimal places kept in the daily average.
    private static let averageScale = 2

    private let transactions: any TransactionRepository
    private let categories: any CategoryRepository
    private let calendar: Calendar
    private let now: @Sendable () -> Date

    /// Creates the use case.
    /// - Parameter calendar: decides where months and days start (the device time zone in the app).
    public init(
        transactions: any TransactionRepository,
        categories: any CategoryRepository,
        calendar: Calendar,
        now: @escaping @Sendable () -> Date
    ) {
        self.transactions = transactions
        self.categories = categories
        self.calendar = calendar
        self.now = now
    }

    /// Returns the summary of the month containing `date`, with its breakdown for `kind`.
    public func callAsFunction(monthContaining date: Date, kind: CategoryKind) async throws -> MonthlySummary {
        let allTransactions = try await transactions.all()
        let month = monthInterval(containing: date)
        let counted = allTransactions.filter { month.contains($0.date) && $0.date < month.end && $0.isCounted }
        let ofKind = counted.filter { $0.kind?.categoryKind == kind }
        let total = sum(ofKind)
        let days = dailyTotals(in: month, from: ofKind)
        let elapsedDays = max(1, days.count { !$0.isFuture })

        return MonthlySummary(
            monthStart: month.start,
            kind: kind,
            total: total,
            incomeTotal: sum(counted.filter { $0.kind == .income }),
            expenseTotal: sum(counted.filter { $0.kind == .expense }),
            averagePerDay: rounded(total / Decimal(elapsedDays)),
            peakDay: total > 0 ? days.max { $0.total < $1.total } : nil,
            categories: try await categoryTotals(from: ofKind, total: total),
            days: days,
            pendingCount: allTransactions.count { $0.status == .pending }
        )
    }

    // MARK: - Steps

    private func monthInterval(containing date: Date) -> DateInterval {
        calendar.dateInterval(of: .month, for: date) ?? DateInterval(start: date, duration: 0)
    }

    private func dailyTotals(in month: DateInterval, from transactions: [Transaction]) -> [DailyTotal] {
        let today = calendar.startOfDay(for: now())
        let byDay = Dictionary(grouping: transactions) { calendar.startOfDay(for: $0.date) }
        var days: [DailyTotal] = []
        var dayStart = month.start
        while dayStart < month.end {
            let dayTransactions = byDay[dayStart] ?? []
            let byCategory = Dictionary(grouping: dayTransactions, by: \.categoryID).mapValues(sum)
            days.append(DailyTotal(date: dayStart, total: sum(dayTransactions), byCategory: byCategory, isFuture: dayStart > today))
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
                break
            }
            dayStart = nextDay
        }
        return days
    }

    private func categoryTotals(from transactions: [Transaction], total: Decimal) async throws -> [CategoryTotal] {
        guard total > 0 else {
            return []
        }
        let categoriesByID = Dictionary(try await categories.all().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return Dictionary(grouping: transactions, by: \.categoryID)
            .map { categoryID, grouped in
                let categoryTotal = sum(grouped)
                let category = categoryID.flatMap { categoriesByID[$0] }
                return CategoryTotal(category: category, total: categoryTotal, share: fraction(categoryTotal, of: total))
            }
            .sorted { lhs, rhs in
                lhs.total != rhs.total ? lhs.total > rhs.total : (lhs.category?.name ?? "") < (rhs.category?.name ?? "")
            }
    }

    // MARK: - Arithmetic

    private func sum(_ transactions: [Transaction]) -> Decimal {
        transactions.reduce(0) { $0 + ($1.amount ?? 0) }
    }

    private func rounded(_ value: Decimal) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, Self.averageScale, .plain)
        return result
    }

    private func fraction(_ part: Decimal, of whole: Decimal) -> Double {
        NSDecimalNumber(decimal: part / whole).doubleValue
    }
}

//
//  MonthlySummary.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// One month's income and expenses, as the Summary tab shows it.
public struct MonthlySummary: Equatable, Sendable {
    public let monthStart: Date
    /// The kind that `total`, `averagePerDay`, `peakDay`, `categories` and `days` describe.
    public let kind: CategoryKind
    /// Sum of the counted transactions of `kind`.
    public let total: Decimal
    /// Sum of the month's counted income.
    public let incomeTotal: Decimal
    /// Sum of the month's counted expenses.
    public let expenseTotal: Decimal
    /// `total` over the elapsed days, rounded to 2 places.
    public let averagePerDay: Decimal
    /// The day with the highest total; nil when the month has nothing of `kind`.
    public let peakDay: DailyTotal?
    /// Totals per category, highest first.
    public let categories: [CategoryTotal]
    /// One entry per calendar day of the month.
    public let days: [DailyTotal]
    /// Transactions waiting in the Review queue, across all months.
    public let pendingCount: Int

    /// Creates a summary.
    public init(
        monthStart: Date,
        kind: CategoryKind,
        total: Decimal,
        incomeTotal: Decimal,
        expenseTotal: Decimal,
        averagePerDay: Decimal,
        peakDay: DailyTotal?,
        categories: [CategoryTotal],
        days: [DailyTotal],
        pendingCount: Int
    ) {
        self.monthStart = monthStart
        self.kind = kind
        self.total = total
        self.incomeTotal = incomeTotal
        self.expenseTotal = expenseTotal
        self.averagePerDay = averagePerDay
        self.peakDay = peakDay
        self.categories = categories
        self.days = days
        self.pendingCount = pendingCount
    }

    /// Income minus expenses; negative when more went out than came in.
    public var net: Decimal {
        incomeTotal - expenseTotal
    }
}

/// A category's share of the month.
public struct CategoryTotal: Equatable, Sendable {
    /// The category; nil for transactions without one.
    public let category: Category?
    public let total: Decimal
    /// `total` as a fraction of the month total, from 0 to 1.
    public let share: Double

    /// Creates a category total.
    public init(category: Category?, total: Decimal, share: Double) {
        self.category = category
        self.total = total
        self.share = share
    }
}

/// One calendar day's spending.
public struct DailyTotal: Equatable, Sendable {
    /// The start of the day.
    public let date: Date
    public let total: Decimal
    /// Totals keyed by category id; nil collects transactions without a category.
    public let byCategory: [UUID?: Decimal]
    /// True for days after today.
    public let isFuture: Bool

    /// Creates a daily total.
    public init(date: Date, total: Decimal, byCategory: [UUID?: Decimal], isFuture: Bool) {
        self.date = date
        self.total = total
        self.byCategory = byCategory
        self.isFuture = isFuture
    }
}

//
//  Debt.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Money the owner still has to pay, such as a loan or a paylater. No wallet, transaction or summary reads it.
public struct Debt: Equatable, Identifiable, Sendable {
    public let id: UUID
    /// The display name; two debts may share one.
    public var name: String
    /// What is left to pay, in rupiah; 0 means paid off.
    public var remainingAmount: Decimal
    /// 12:00 on the due day, so the day stays the same in every Indonesian time zone.
    public var dueDate: Date
    /// The day of the month the owner chose, 1...31; a shorter month uses its last day instead.
    public var dueDay: Int
    /// True for a debt paid every month; false for one paid once.
    public var repeatsMonthly: Bool
    /// The usual monthly payment; nil when unknown or for a one-time debt.
    public var monthlyInstallment: Decimal?
    public let createdAt: Date

    /// Creates a debt.
    public init(
        id: UUID = UUID(),
        name: String,
        remainingAmount: Decimal,
        dueDate: Date,
        dueDay: Int,
        repeatsMonthly: Bool,
        monthlyInstallment: Decimal? = nil,
        createdAt: Date
    ) {
        self.id = id
        self.name = name
        self.remainingAmount = remainingAmount
        self.dueDate = dueDate
        self.dueDay = dueDay
        self.repeatsMonthly = repeatsMonthly
        self.monthlyInstallment = monthlyInstallment
        self.createdAt = createdAt
    }
}

// MARK: - Payment and due date rules

public extension Debt {
    /// True when nothing is left to pay.
    var isPaidOff: Bool {
        remainingAmount <= 0
    }

    /// What the next payment probably is; nil when the owner has to say.
    var suggestedPayment: Decimal? {
        guard !isPaidOff else {
            return nil
        }
        guard repeatsMonthly else {
            return remainingAmount
        }
        return monthlyInstallment.map { min($0, remainingAmount) }
    }

    /// Calendar days from `now` to the due day; negative once it has passed.
    func daysUntilDue(from now: Date, calendar: Calendar) -> Int {
        CalendarDay.days(from: now, to: dueDate, calendar: calendar)
    }

    /// True from the day after the due day until the debt is paid off.
    func isOverdue(at now: Date, calendar: Calendar) -> Bool {
        !isPaidOff && daysUntilDue(from: now, calendar: calendar) < 0
    }

    /// Returns the debt after a payment. A monthly debt with something left moves to the month after its old due date.
    /// - Throws: `DomainError.invalidAmount` unless `amount` is above 0 and at most what is left.
    func paying(_ amount: Decimal, calendar: Calendar) throws -> Debt {
        guard amount > 0, amount <= remainingAmount else {
            throw DomainError.invalidAmount
        }
        var paid = self
        paid.remainingAmount -= amount
        if repeatsMonthly, !paid.isPaidOff {
            paid.dueDate = DebtRules.nextDueDate(after: dueDate, dueDay: dueDay, calendar: calendar)
        }
        return paid
    }

    /// Returns the debt as it was before `payment`. A due date the owner chose since then stays.
    func undoing(_ payment: DebtPayment, calendar: Calendar) -> Debt {
        var undone = self
        undone.remainingAmount += payment.amount
        if calendar.isDate(dueDate, inSameDayAs: payment.nextDueDate) {
            undone.dueDate = payment.dueDate
        }
        return undone
    }
}

// MARK: - Due date calculation

/// Where due dates fall.
enum DebtRules {
    /// Returns 12:00 on the calendar day of `day`.
    static func dueDate(on day: Date, calendar: Calendar) -> Date {
        CalendarDay.noon(on: day, calendar: calendar)
    }

    /// Returns the due date in the month after `dueDate`: on `dueDay`, or on the last day of a shorter month.
    /// Adding a month to `dueDate` itself would lose the 31st after February.
    static func nextDueDate(after dueDate: Date, dueDay: Int, calendar: Calendar) -> Date {
        guard let month = calendar.dateInterval(of: .month, for: dueDate),
              let daysInNextMonth = calendar.range(of: .day, in: .month, for: month.end),
              let day = calendar.date(byAdding: .day, value: min(dueDay, daysInNextMonth.count) - 1, to: month.end) else {
            return dueDate
        }
        return self.dueDate(on: day, calendar: calendar)
    }
}

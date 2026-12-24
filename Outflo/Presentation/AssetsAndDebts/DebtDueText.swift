//
//  DebtDueText.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation

/// A debt card's second line: when it is due, then the installment or how many days are left.
enum DebtDueText {
    // MARK: - Constants

    /// Further away than this, the date alone says enough.
    private static let furthestCountedDay = 30
    private static let separator = " · "
    private static let todayKey = "debt.due.today"
    private static let tomorrowKey = "debt.due.tomorrow"
    private static let inDaysKey = "debt.due.inDays %lld"
    private static let perMonthKey = "debt.perMonth %@"

    // MARK: - Text

    /// Returns "Jan 5, 2027 · in 12 days" or "Jan 20, 2027 · 500,000/month"; an overdue debt has no days left to name.
    static func detail(for debt: Debt, today: Date, calendar: Calendar, mask: AmountMask) -> String {
        line(for: debt, today: today, calendar: calendar, language: mask.language) { installment in
            mask.shown(MoneyFormatter.plain(installment, language: mask.language))
        }
    }

    /// Returns `detail` as VoiceOver reads it, with "Rp" in the installment.
    static func spokenDetail(for debt: Debt, today: Date, calendar: Calendar, mask: AmountMask) -> String {
        line(for: debt, today: today, calendar: calendar, language: mask.language) { installment in
            mask.spoken(MoneyFormatter.string(installment, language: mask.language))
        }
    }

    /// Returns a due date such as "Jan 5, 2027" or "5 Jan 2027".
    static func date(_ date: Date, calendar: Calendar, language: AppLanguage) -> String {
        date.formatted(
            Date.FormatStyle(locale: language.locale, calendar: calendar, timeZone: calendar.timeZone)
                .day()
                .month(.abbreviated)
                .year()
        )
    }

    // MARK: - Helpers

    private static func line(
        for debt: Debt,
        today: Date,
        calendar: Calendar,
        language: AppLanguage,
        installmentText: (Decimal) -> String
    ) -> String {
        let dueText = date(debt.dueDate, calendar: calendar, language: language)
        let addition: String?
        if let installment = debt.monthlyInstallment {
            addition = String(format: Localizer.string(perMonthKey, language: language), installmentText(installment))
        } else {
            addition = relativeDay(debt.daysUntilDue(from: today, calendar: calendar), language: language)
        }
        return [dueText, addition].compactMap(\.self).joined(separator: separator)
    }

    /// "Today", "Tomorrow" or "in 12 days"; nil for a day that has passed or is too far away.
    private static func relativeDay(_ days: Int, language: AppLanguage) -> String? {
        switch days {
        case 0: Localizer.string(todayKey, language: language)
        case 1: Localizer.string(tomorrowKey, language: language)
        case 2...furthestCountedDay: String(format: Localizer.string(inDaysKey, language: language), days)
        default: nil
        }
    }
}

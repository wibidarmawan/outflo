//
//  DebtDueText.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation

/// A debt row's second line: when it is due, then the installment or how many days are left.
enum DebtDueText {
    // MARK: - Constants

    private static let perMonthKey = "debt.perMonth %@"

    // MARK: - Text

    /// Returns "Jan 5, 2027 · in 12 days" or "Jan 20, 2027 · Rp500,000/month"; an overdue debt has no days left to name.
    static func detail(for debt: Debt, today: Date, calendar: Calendar, mask: AmountMask) -> String {
        line(for: debt, today: today, calendar: calendar, language: mask.language) { installment in
            mask.shown(MoneyFormatter.string(installment, language: mask.language))
        }
    }

    /// Returns `detail` as VoiceOver reads it: a hidden installment is "Amount hidden" instead of dots.
    static func spokenDetail(for debt: Debt, today: Date, calendar: Calendar, mask: AmountMask) -> String {
        line(for: debt, today: today, calendar: calendar, language: mask.language) { installment in
            mask.spoken(MoneyFormatter.string(installment, language: mask.language))
        }
    }

    // MARK: - Helpers

    private static func line(
        for debt: Debt,
        today: Date,
        calendar: Calendar,
        language: AppLanguage,
        installmentText: (Decimal) -> String
    ) -> String {
        guard let installment = debt.monthlyInstallment else {
            return DueDateText.detail(for: debt.dueDate, today: today, calendar: calendar, language: language)
        }
        return [
            DueDateText.date(debt.dueDate, calendar: calendar, language: language),
            String(format: Localizer.string(perMonthKey, language: language), installmentText(installment)),
        ].joined(separator: DueDateText.separator)
    }
}

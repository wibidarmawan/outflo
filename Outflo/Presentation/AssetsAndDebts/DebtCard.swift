//
//  DebtCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

/// One debt: its name with what is left, and when it is due.
/// A paid-off debt shows "Paid off" instead of an amount and a date.
struct DebtCard: View {
    // MARK: - Constants

    static let symbolName = "calendar.badge.clock"

    // MARK: - Properties

    let debt: Debt
    /// Decides what is overdue and how many days are left.
    let today: Date
    let calendar: Calendar
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts

    // MARK: - Body

    var body: some View {
        AssetCard(symbolName: Self.symbolName, name: debt.name, amount: debt.isPaidOff ? nil : debt.remainingAmount) {
            if debt.isPaidOff {
                Text("debt.paidOff")
            } else {
                DueDateLine(
                    isOverdue: debt.isOverdue(at: today, calendar: calendar),
                    text: DebtDueText.detail(for: debt, today: today, calendar: calendar, mask: mask),
                    spokenText: DebtDueText.spokenDetail(for: debt, today: today, calendar: calendar, mask: mask)
                )
            }
        }
    }

    // MARK: - Helpers

    /// Hides the installment while the owner wants that.
    private var mask: AmountMask {
        AmountMask(isHidden: hidesAmounts, language: AppLanguage(locale: locale))
    }
}

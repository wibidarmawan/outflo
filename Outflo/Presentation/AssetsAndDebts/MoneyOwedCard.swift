//
//  MoneyOwedCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// Money one person owes: the name with what is still owed, and when it should be back.
/// A settled one shows "Paid off" instead of an amount and a date.
struct MoneyOwedCard: View {
    // MARK: - Constants

    static let symbolName = "person.badge.clock"
    private static let noDateKey = "owed.noDate"

    // MARK: - Properties

    let moneyOwed: MoneyOwed
    /// Decides what is overdue and how many days are left.
    let today: Date
    let calendar: Calendar
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        AssetCard(
            symbolName: Self.symbolName,
            name: moneyOwed.name,
            amount: moneyOwed.isSettled ? nil : moneyOwed.remainingAmount
        ) {
            if moneyOwed.isSettled {
                Text("debt.paidOff")
            } else {
                DueDateLine(isOverdue: moneyOwed.isOverdue(at: today, calendar: calendar), text: dueText)
            }
        }
    }

    // MARK: - Text

    /// One string for both cases, so adding or removing the date fades the text instead of swapping the view.
    private var dueText: String {
        let language = AppLanguage(locale: locale)
        guard let dueDate = moneyOwed.dueDate else {
            return Localizer.string(Self.noDateKey, language: language)
        }
        return DueDateText.detail(for: dueDate, today: today, calendar: calendar, language: language)
    }
}

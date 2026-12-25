//
//  DebtPaymentRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// One recorded payment: the day it was paid over the due date it covered, and the amount; stacked at accessibility text sizes.
struct DebtPaymentRow: View {
    // MARK: - Constants

    private static let spacing: CGFloat = 12
    private static let stackedSpacing: CGFloat = 6
    private static let lineSpacing: CGFloat = 2

    // MARK: - Properties

    let payment: DebtPayment
    let calendar: Calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Self.stackedSpacing))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Self.spacing))
        layout {
            dates
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: MoneyFormatter.string(payment.amount, language: language))
                .fontWeight(.semibold)
                .foregroundStyle(Color(.ink))
                .monospacedDigit()
                .layoutPriority(1)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Subviews

    private var dates: some View {
        VStack(alignment: .leading, spacing: Self.lineSpacing) {
            Text(verbatim: dateText(payment.paidAt))
                .fontWeight(.semibold)
                .foregroundStyle(Color(.ink))
            Text("debt.history.due \(dateText(payment.dueDate))")
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    // MARK: - Text

    private func dateText(_ date: Date) -> String {
        DueDateText.date(date, calendar: calendar, language: language)
    }

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }
}

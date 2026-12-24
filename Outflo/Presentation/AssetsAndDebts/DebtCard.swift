//
//  DebtCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

/// One debt: a neutral chip, its name with what is left, and when it is due; stacked at accessibility text sizes.
/// A paid-off debt shows "Paid off" instead of an amount and a date.
struct DebtCard: View {
    // MARK: - Constants

    static let symbolName = "calendar.badge.clock"
    private static let iconSize: CGFloat = 46
    private static let spacing: CGFloat = 12
    private static let stackedSpacing: CGFloat = 6
    private static let lineSpacing: CGFloat = 2
    private static let detailSpacing: CGFloat = 5

    // MARK: - Properties

    let debt: Debt
    /// Decides what is overdue and how many days are left.
    let today: Date
    let calendar: Calendar
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Self.stackedSpacing))
            : AnyLayout(HStackLayout(spacing: Self.spacing))
        layout {
            KindIcon(symbolName: Self.symbolName, size: Self.iconSize)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Self.lineSpacing) {
                nameAndAmount(isStacked: isStacked)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color(.ink))
                detail
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Name and amount

    @ViewBuilder
    private func nameAndAmount(isStacked: Bool) -> some View {
        if debt.isPaidOff {
            wrappingName
        } else if isStacked {
            stackedNameAndAmount
        } else {
            // A long name keeps all its letters: the amount drops under it.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Self.spacing) {
                    name
                        .frame(maxWidth: .infinity, alignment: .leading)
                    RollingAmount(amount: debt.remainingAmount)
                        .layoutPriority(1)
                }
                stackedNameAndAmount
            }
        }
    }

    private var stackedNameAndAmount: some View {
        VStack(alignment: .leading, spacing: Self.lineSpacing) {
            wrappingName
            RollingAmount(amount: debt.remainingAmount, alignment: .leading)
        }
    }

    private var wrappingName: some View {
        name
            .fixedSize(horizontal: false, vertical: true)
    }

    private var name: some View {
        Text(verbatim: debt.name)
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        if debt.isPaidOff {
            Text("debt.paidOff")
        } else if debt.isOverdue(at: today, calendar: calendar) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: Self.detailSpacing) {
                    overdueLabel
                    Text(verbatim: "·")
                        .accessibilityHidden(true)
                    dueText
                }
                VStack(alignment: .leading, spacing: Self.lineSpacing) {
                    overdueLabel
                    dueText
                }
            }
        } else {
            dueText
        }
    }

    private var overdueLabel: some View {
        NeedsCheckLabel("debt.overdue")
            .labelStyle(CompactLabelStyle())
            .fontWeight(.semibold)
            .foregroundStyle(Color(.attention))
    }

    private var dueText: some View {
        Text(verbatim: DebtDueText.detail(for: debt, today: today, calendar: calendar, mask: mask))
            .contentTransition(.opacity)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(
                Text(verbatim: DebtDueText.spokenDetail(for: debt, today: today, calendar: calendar, mask: mask))
            )
    }

    /// Hides the installment while the owner wants that.
    private var mask: AmountMask {
        AmountMask(isHidden: hidesAmounts, language: AppLanguage(locale: locale))
    }
}

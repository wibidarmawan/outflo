//
//  DebtHistorySection.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// The payment history in the debt form: the total, the last payments, a way to all of them, and Undo Last Payment.
struct DebtHistorySection: View {
    // MARK: - Constants

    private static let spacing: CGFloat = 12
    private static let lineSpacing: CGFloat = 2

    // MARK: - Properties

    let viewModel: DebtFormViewModel
    /// Called by Undo Last Payment; the form asks first.
    let onUndo: () -> Void
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        Section {
            if viewModel.payments.isEmpty {
                Text("debt.history.empty")
                    .foregroundStyle(Color(.inkSecondary))
            }
            ForEach(viewModel.recentPayments) { payment in
                DebtPaymentRow(payment: payment, calendar: viewModel.calendar)
            }
            if viewModel.payments.count > viewModel.recentPayments.count {
                allPaymentsLink
            }
        } header: {
            header
        }
        .surfaceRows()
        if !viewModel.payments.isEmpty {
            undoSection
                .surfaceRows()
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private var header: some View {
        if viewModel.payments.isEmpty {
            title
        } else {
            // The total drops below the title when it doesn't fit beside it.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
                    title
                        .frame(maxWidth: .infinity, alignment: .leading)
                    total
                }
                VStack(alignment: .leading, spacing: Self.lineSpacing) {
                    title
                    total
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
    }

    private var title: some View {
        Text("debt.history.title")
            .foregroundStyle(Color(.inkSecondary))
    }

    private var total: some View {
        Text("debt.history.total \(MoneyFormatter.string(viewModel.totalPaid, language: AppLanguage(locale: locale)))")
            .foregroundStyle(Color(.inkSecondary))
            .monospacedDigit()
    }

    private var allPaymentsLink: some View {
        NavigationLink {
            DebtHistoryView(
                debtName: viewModel.debt?.name ?? "",
                payments: viewModel.payments,
                calendar: viewModel.calendar
            )
        } label: {
            Text("debt.history.all \(viewModel.payments.count)")
                .fontWeight(.semibold)
                .foregroundStyle(Color(.ink))
        }
    }

    private var undoSection: some View {
        Section {
            Button(action: onUndo) {
                Text("debt.undo")
                    .foregroundStyle(viewModel.canUndoPayment ? Color(.ink) : Color(.inkSecondary))
            }
            .disabled(!viewModel.canUndoPayment)
        }
    }
}

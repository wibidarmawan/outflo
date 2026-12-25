//
//  DebtHistoryView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// Every payment recorded on one debt, the last recorded first. Pushed from the debt form.
struct DebtHistoryView: View {
    // MARK: - Properties

    let debtName: String
    let payments: [DebtPayment]
    let calendar: Calendar

    // MARK: - Body

    var body: some View {
        List {
            Section {
                ForEach(payments) { payment in
                    DebtPaymentRow(payment: payment, calendar: calendar)
                }
            } header: {
                Text(verbatim: debtName)
                    .foregroundStyle(Color(.inkSecondary))
            }
            .surfaceRows()
        }
        .groundBackground()
        .navigationTitle(Text("debt.history.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

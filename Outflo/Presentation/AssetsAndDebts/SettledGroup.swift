//
//  SettledGroup.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// The folded cards of a type that are paid off, under "Paid off (n)".
struct SettledGroup<Rows: View>: View {
    // MARK: - Properties

    let count: Int
    @Binding var isExpanded: Bool
    @ViewBuilder let rows: () -> Rows
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            rows()
        } label: {
            Text("debts.paidOff \(count)")
                .foregroundStyle(Color(.inkSecondary))
                .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
        }
    }
}

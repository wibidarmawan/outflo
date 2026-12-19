//
//  MonthStepper.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftUI

/// "‹ December 2026 ›": steps between months; the forward button is disabled on the current month.
struct MonthStepper: View {
    // MARK: - Properties

    let month: Date
    let canGoToNextMonth: Bool
    let previousMonth: @MainActor () async -> Void
    let nextMonth: @MainActor () async -> Void

    // MARK: - Body

    var body: some View {
        HStack {
            Button("summary.previousMonth", systemImage: "chevron.left") {
                Task { await previousMonth() }
            }
            Spacer()
            Text(month, format: .dateTime.month(.wide).year())
                .font(.headline)
            Spacer()
            Button("summary.nextMonth", systemImage: "chevron.right") {
                Task { await nextMonth() }
            }
            .disabled(!canGoToNextMonth)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .fontWeight(.semibold)
    }
}

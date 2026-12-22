//
//  ReviewPromptRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftUI

/// The "N transactions to review" row that opens the Review tab.
struct ReviewPromptRow: View {
    // MARK: - Constants

    private static let dotSize: CGFloat = 8

    // MARK: - Properties

    /// Transactions waiting for review; the row is only shown when this is above zero.
    let pendingCount: Int
    /// Switches to the Review tab.
    let openReview: @MainActor () -> Void

    // MARK: - Body

    var body: some View {
        Button(action: openReview) {
            HStack(spacing: 10) {
                Circle()
                    .fill(.red)
                    .frame(width: Self.dotSize, height: Self.dotSize)
                    .accessibilityHidden(true)
                Text("summary.toReview \(pendingCount)")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(.primary)
        .accessibilityHint("summary.toReview.hint")
    }
}

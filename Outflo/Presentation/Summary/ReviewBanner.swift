//
//  ReviewBanner.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import SwiftUI

/// The glass "N transactions to review" capsule above the tab bar; it opens the Review tab.
struct ReviewBanner: View {
    // MARK: - Constants

    private static let textSpacing: CGFloat = 8
    private static let horizontalInset: CGFloat = 20
    private static let verticalInset: CGFloat = 13
    private static let screenMargin: CGFloat = 16
    private static let tabBarGap: CGFloat = 8

    // MARK: - Properties

    /// Transactions waiting for review; the banner is only shown when this is above zero.
    let pendingCount: Int
    /// Switches to the Review tab.
    let openReview: @MainActor () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        Button(action: openReview) {
            HStack(spacing: Self.textSpacing) {
                Text("summary.toReview \(pendingCount)")
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color(.ink))
            .padding(.horizontal, Self.horizontalInset)
            .padding(.vertical, Self.verticalInset)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityHint("summary.toReview.hint")
        .padding(.horizontal, Self.screenMargin)
        .padding(.bottom, Self.tabBarGap)
    }
}

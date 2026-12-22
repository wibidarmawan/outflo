//
//  ReviewBanner.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import SwiftUI

/// The glass "N transactions to review" banner above the tab bar; it opens the Review tab.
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        Button(action: openReview) {
            HStack(spacing: Self.textSpacing) {
                Text("summary.toReview \(pendingCount)")
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color(.ink))
            .padding(.horizontal, Self.horizontalInset)
            .padding(.vertical, Self.verticalInset)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: shape)
        .accessibilityHint("summary.toReview.hint")
        .padding(.horizontal, Self.screenMargin)
        .padding(.bottom, Self.tabBarGap)
    }

    // MARK: - Style

    /// A capsule; at accessibility sizes the text wraps, and a tall capsule's curve would cut into it.
    private var shape: AnyShape {
        dynamicTypeSize.isAccessibilitySize
            ? AnyShape(.rect(cornerRadius: SurfaceRadius.card, style: .continuous))
            : AnyShape(.capsule)
    }
}

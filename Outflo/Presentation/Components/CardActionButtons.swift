//
//  CardActionButtons.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import SwiftUI

/// A card's two answers: `Raised` for leaving things as they are, then the accent for the suggested one.
/// Side by side at equal widths, or stacked when the titles don't fit on one line.
struct CardActionButtons: View {
    // MARK: - Constants

    /// With the button's own padding, this makes it at least 44pt high.
    private static let labelMinHeight: CGFloat = 32
    private static let spacing: CGFloat = 10

    // MARK: - Properties

    /// The title of the answer that leaves things as they are.
    let secondaryKey: LocalizedStringKey
    /// The title of the suggested answer.
    let primaryKey: LocalizedStringKey
    /// False while the suggested answer still needs something from the owner.
    var isPrimaryEnabled = true
    /// Called when the owner taps the first button.
    let onSecondary: () -> Void
    /// Called when the owner taps the second, accent button.
    let onPrimary: () -> Void
    /// At accessibility text sizes the buttons stack vertically so labels never truncate.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Self.spacing) {
                        secondaryButton
                        primaryButton
                    }
                    stacked
                }
            }
        }
        // Both are filled, each with its own tint: `.bordered` would fade the `Raised` fill.
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
    }

    // MARK: - Subviews

    private var stacked: some View {
        VStack(spacing: Self.spacing) {
            secondaryButton
            primaryButton
        }
    }

    private var secondaryButton: some View {
        Button(action: onSecondary) {
            title(secondaryKey)
                .foregroundStyle(Color(.ink))
        }
        .tint(Color(.raised))
    }

    private var primaryButton: some View {
        Button(action: onPrimary) {
            title(primaryKey)
                // The fill is the accent tint, so the title takes the background color to stay readable.
                .foregroundStyle(isPrimaryEnabled ? Color(.ground) : Color(.inkSecondary))
        }
        .disabled(!isPrimaryEnabled)
    }

    private func title(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
            .frame(maxWidth: .infinity, minHeight: Self.labelMinHeight)
    }
}

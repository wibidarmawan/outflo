//
//  ReceiptReadingOverlay.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import SwiftUI

/// Dims the screen and blocks taps while a receipt is being read. It has to cover the tab bar too.
struct ReceiptReadingOverlay: View {
    // MARK: - Constants

    private static let dimOpacity = 0.4
    private static let cardCornerRadius: CGFloat = 20
    private static let cardPadding: CGFloat = 24

    // MARK: - Body

    var body: some View {
        ZStack {
            Color.black.opacity(Self.dimOpacity)
                .ignoresSafeArea()
            ProgressView("scan.reading")
                .controlSize(.large)
                .multilineTextAlignment(.center)
                .padding(Self.cardPadding)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Self.cardCornerRadius, style: .continuous))
                .padding(Self.cardPadding)
        }
        .accessibilityAddTraits(.isModal)
    }
}

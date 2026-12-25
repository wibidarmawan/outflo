//
//  AssetRowButton.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// A card in the list that opens its form and swipes to delete.
struct AssetRowButton<Card: View>: View {
    // MARK: - Properties

    let onOpen: @MainActor () -> Void
    /// Called by the swipe; the screen asks before deleting.
    let onDelete: @MainActor () -> Void
    @ViewBuilder let card: () -> Card

    // MARK: - Body

    var body: some View {
        Button(action: onOpen) {
            card()
        }
        .foregroundStyle(.primary)
        .swipeActions(edge: .trailing) {
            // Not role .destructive: that role hides the row before the owner answers the dialog.
            Button("review.delete", systemImage: "trash", action: onDelete)
                .tint(.red)
        }
    }
}

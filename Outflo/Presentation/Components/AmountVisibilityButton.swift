//
//  AmountVisibilityButton.swift
//  Outflo
//
//  Created by Wibi Darmawan on 23/12/26.
//

import SwiftUI

/// The eye level with a screen's main amount or in its toolbar, which hides or shows every amount on Summary, Assets & Debts and Wallets.
struct AmountVisibilityButton: View {
    // MARK: - Constants

    private static let tapSize: CGFloat = 44
    /// Lets the tap area reach past a short line of text without making that line taller.
    private static let verticalOverhang: CGFloat = 12
    /// The eye grows less than the text, so the amount beside it keeps its room.
    private static let maximumTypeSize = DynamicTypeSize.accessibility1
    /// Short enough to serve Reduce Motion too.
    private static let fade = Animation.easeInOut(duration: 0.2)

    // MARK: - Properties

    /// True while amounts are hidden.
    let isHidden: Bool
    /// Called when tapped.
    let toggle: @MainActor () -> Void
    /// Triggers the haptic; `isHidden` would also trigger it in the eyes of screens that aren't shown.
    @State private var tapCount = 0

    // MARK: - Body

    var body: some View {
        Button {
            tapCount += 1
            withAnimation(Self.fade) {
                toggle()
            }
        } label: {
            Label(isHidden ? "amounts.show" : "amounts.hide", systemImage: isHidden ? "eye.slash" : "eye")
                .labelStyle(.iconOnly)
                .font(.body)
                .foregroundStyle(Color(.inkSecondary))
                .frame(minWidth: Self.tapSize, minHeight: Self.tapSize)
                .contentShape(.rect)
        }
        // Borderless, or a list row would take over the tap.
        .buttonStyle(.borderless)
        .padding(.vertical, -Self.verticalOverhang)
        .sensoryFeedback(.selection, trigger: tapCount)
        .dynamicTypeSize(...Self.maximumTypeSize)
    }
}

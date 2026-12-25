//
//  SettledGroup.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// The folded items of a type that are paid off, under "Paid off (n)". Plain rows instead of a `DisclosureGroup`,
/// so every one of them can draw its own part of the type's card.
struct SettledGroup<Rows: View>: View {
    // MARK: - Constants

    private static var openAngle: Angle { .degrees(90) }

    // MARK: - Properties

    let count: Int
    /// True while the "Paid off (n)" row ends the card.
    let isLast: Bool
    @Binding var isExpanded: Bool
    /// Each row brings its own `sectionCardRow`.
    @ViewBuilder let rows: () -> Rows
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        Button(action: toggle) {
            HStack {
                title
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .imageScale(.small)
                    .fontWeight(.semibold)
                    .rotationEffect(isExpanded ? Self.openAngle : .zero)
                    .accessibilityHidden(true)
            }
            .font(.subheadline)
            .foregroundStyle(Color(.inkSecondary))
            .frame(minHeight: SectionCardLayout.buttonContentHeight)
            .contentShape(.rect)
        }
        .accessibilityValue(Text(isExpanded ? "assets.group.expanded" : "assets.group.collapsed"))
        .sectionCardRow(SectionCardPosition(isLast: isLast), line: .content)
        if isExpanded {
            rows()
        }
    }

    // MARK: - Subviews

    private var title: some View {
        Text("debts.paidOff \(count)")
            .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
    }

    // MARK: - Actions

    private func toggle() {
        withAnimation(AssetsAndDebtsMotion.listChange(reduceMotion: reduceMotion)) {
            isExpanded.toggle()
        }
    }
}

//
//  SurfaceStyle.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import SwiftUI

/// Corner radii shared by every surface; all of them use continuous corners.
enum SurfaceRadius {
    /// Cards and grouped rows.
    static let card: CGFloat = 22
    /// The top corners of Summary's panel.
    static let panel: CGFloat = 28
    /// One day in the spending calendar.
    static let calendarCell: CGFloat = 11
}

/// The space around rows that sit straight on the ground.
enum GroundRowInset {
    /// The screen's margin.
    static let horizontal: CGFloat = 20
    /// Above and below each row.
    static let vertical: CGFloat = 8
}

/// The space around and inside rows that are each their own card.
enum CardRowInset {
    /// Between two cards; pass it to `.listRowSpacing` and `.listSectionSpacing`.
    static let spacing: CGFloat = 12
    /// From the card's edge to its content.
    static let content: CGFloat = 16
}

extension View {
    /// Puts the `Ground` color behind a screen, in place of the system background of a list, form or scroll view.
    func groundBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Color(.ground))
    }

    /// Gives list rows the `Surface` color and `Hairline` separators; apply it to sections or rows, not to the list.
    func surfaceRows() -> some View {
        listRowBackground(Color(.surface))
            .listRowSeparatorTint(Color(.hairline))
    }

    /// Puts list rows straight on the ground, without a card or separators; apply it to rows of a plain list.
    func groundRows() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(
                top: GroundRowInset.vertical,
                leading: GroundRowInset.horizontal,
                bottom: GroundRowInset.vertical,
                trailing: GroundRowInset.horizontal
            ))
    }

    /// Puts whole sections of a grouped list straight on the ground.
    /// They reach the screen's edges, because the list rounds a section's corners and would cut text that starts there.
    func groundSections() -> some View {
        listSectionMargins(.horizontal, 0)
            .groundRows()
    }

    /// Makes each list row its own `Surface` card on the ground; apply it to rows of a plain list.
    func cardRows() -> some View {
        listRowBackground(
            RoundedRectangle(cornerRadius: SurfaceRadius.card, style: .continuous)
                .fill(Color(.surface))
                .padding(.horizontal, GroundRowInset.horizontal)
        )
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(
            top: CardRowInset.content,
            leading: GroundRowInset.horizontal + CardRowInset.content,
            bottom: CardRowInset.content,
            trailing: GroundRowInset.horizontal + CardRowInset.content
        ))
    }
}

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
}

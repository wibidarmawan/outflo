//
//  DueDateLine.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// A card's second line when something is still owed: the date, after "Overdue" once it has passed.
struct DueDateLine: View {
    // MARK: - Constants

    private static let spacing: CGFloat = 5
    private static let lineSpacing: CGFloat = 2

    // MARK: - Properties

    let isOverdue: Bool
    let text: String
    /// What VoiceOver reads instead of `text`; nil reads it as it is.
    var spokenText: String?

    // MARK: - Body

    var body: some View {
        if isOverdue {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
                    overdueLabel
                    Text(verbatim: "·")
                        .accessibilityHidden(true)
                    dueText
                }
                VStack(alignment: .leading, spacing: Self.lineSpacing) {
                    overdueLabel
                    dueText
                }
            }
        } else {
            dueText
        }
    }

    // MARK: - Subviews

    private var overdueLabel: some View {
        NeedsCheckLabel("debt.overdue")
            .labelStyle(CompactLabelStyle())
            .fontWeight(.semibold)
            .foregroundStyle(Color(.attention))
    }

    private var dueText: some View {
        Text(verbatim: text)
            .contentTransition(.opacity)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text(verbatim: spokenText ?? text))
    }
}

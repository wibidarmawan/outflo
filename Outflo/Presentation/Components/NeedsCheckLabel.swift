//
//  NeedsCheckLabel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftUI

/// The `Attention` warning symbol with its text: never the color alone.
struct NeedsCheckLabel: View {
    // MARK: - Constants

    static let symbolName = "exclamationmark.triangle.fill"

    // MARK: - Properties

    private let titleKey: LocalizedStringKey

    /// Creates the label.
    /// - Parameter titleKey: "Needs a check" by default; "Possible duplicate" for duplicates, or another warning.
    init(_ titleKey: LocalizedStringKey = "review.needsCheck") {
        self.titleKey = titleKey
    }

    // MARK: - Body

    var body: some View {
        Label {
            Text(titleKey)
        } icon: {
            Image(systemName: Self.symbolName)
                .foregroundStyle(Color(.attention))
        }
    }
}

// MARK: - Label style

/// Keeps a label's symbol beside its text; a List gives it a column of its own.
struct CompactLabelStyle: LabelStyle {
    private static let spacing: CGFloat = 5

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
            configuration.icon
                .accessibilityHidden(true)
            configuration.title
        }
    }
}

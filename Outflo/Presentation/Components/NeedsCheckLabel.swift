//
//  NeedsCheckLabel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftUI

/// The yellow warning symbol with its text (DESIGN.md "Check Yellow"): never the color alone.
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
                .foregroundStyle(.yellow)
        }
    }
}

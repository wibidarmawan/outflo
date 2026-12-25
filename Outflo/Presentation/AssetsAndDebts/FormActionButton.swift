//
//  FormActionButton.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// The accent button of a form that opens the next step, such as Mark as Paid; a row of its own on the ground.
struct FormActionButton: View {
    // MARK: - Constants

    /// With the button's own padding, this makes it at least 44pt high.
    private static let labelMinHeight: CGFloat = 32

    // MARK: - Properties

    let titleKey: LocalizedStringKey
    let isEnabled: Bool
    /// Called when the owner taps the button.
    let action: @MainActor () -> Void

    // MARK: - Body

    var body: some View {
        Button(action: action) {
            Text(titleKey)
                .fontWeight(.semibold)
                // On the accent fill the title takes the background color; a disabled button has no such fill.
                .foregroundStyle(isEnabled ? Color(.ground) : Color(.inkSecondary))
                .frame(maxWidth: .infinity, minHeight: Self.labelMinHeight)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .disabled(!isEnabled)
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
    }
}

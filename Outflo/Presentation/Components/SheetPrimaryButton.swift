//
//  SheetPrimaryButton.swift
//  Outflo
//
//  Created by Wibi Darmawan on 23/12/26.
//

import SwiftUI

/// The accent button in a sheet's toolbar, such as Add or Save.
struct SheetPrimaryButton: View {
    // MARK: - Properties

    let titleKey: LocalizedStringKey
    let isEnabled: Bool
    /// Called when the owner taps the button.
    let action: () -> Void

    // MARK: - Body

    var body: some View {
        Button(action: action) {
            Text(titleKey)
                .fontWeight(.semibold)
                // On the accent fill the title takes the background color; a disabled button has no such fill.
                .foregroundStyle(isEnabled ? Color(.ground) : Color(.inkSecondary))
        }
        .buttonStyle(.glassProminent)
        .disabled(!isEnabled)
    }
}

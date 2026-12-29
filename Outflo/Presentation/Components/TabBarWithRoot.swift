//
//  TabBarWithRoot.swift
//  Outflo
//
//  Created by Wibi Darmawan on 29/12/26.
//

import SwiftUI

extension View {
    /// Shows the tab bar on a tab's root screen only; apply it to the root, not to the screens it opens.
    /// - Parameter isScreenOpen: whether a screen is pushed onto the root.
    func tabBarStaysWithRoot(isScreenOpen: Bool) -> some View {
        toolbarVisibility(isScreenOpen ? .hidden : .visible, for: .tabBar)
            // Without it the bar disappears and comes back at once.
            .animation(.default, value: isScreenOpen)
    }
}

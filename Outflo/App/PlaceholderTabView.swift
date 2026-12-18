//
//  PlaceholderTabView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftUI

/// Stand-in for a tab whose screen arrives in a later phase.
struct PlaceholderTabView: View {
    let titleKey: LocalizedStringKey
    let systemImage: String

    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label(titleKey, systemImage: systemImage)
            } description: {
                Text("placeholder.nextBuild")
            }
            .navigationTitle(titleKey)
        }
    }
}

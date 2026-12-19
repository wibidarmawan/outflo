//
//  ShortcutGuideView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftUI

/// The six setup steps for the Shortcuts automation, with a button that opens Shortcuts.
struct ShortcutGuideView: View {
    // MARK: - Properties

    @Environment(\.openURL) private var openURL

    // MARK: - Body

    var body: some View {
        List {
            Section {
                ForEach(Array(ShortcutGuide.steps.enumerated()), id: \.offset) { index, step in
                    Label {
                        Text(step)
                    } icon: {
                        Image(systemName: ShortcutGuide.numberSymbol(forStepAt: index))
                            .foregroundStyle(.primary)
                    }
                }
            }
            if let shortcutsURL = ShortcutGuide.shortcutsURL {
                Section {
                    Button("guide.openShortcuts", systemImage: "arrow.up.forward.app") {
                        openURL(shortcutsURL)
                    }
                }
            }
        }
        .navigationTitle("settings.shortcutGuide")
        .navigationBarTitleDisplayMode(.inline)
    }
}

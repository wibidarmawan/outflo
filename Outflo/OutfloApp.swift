//
//  OutfloApp.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftUI

/// The Outflo app entry point; wires the shared container into the root view.
@main
struct OutfloApp: App {
    // MARK: - Properties

    @State private var settingsStore = AppContainer.shared.makeSettingsStore()

    // MARK: - Body

    var body: some Scene {
        WindowGroup {
            RootView(container: AppContainer.shared, settingsStore: settingsStore)
                .environment(settingsStore)
                #if DEBUG
                .task {
                    await AppContainer.shared.seedSampleMonthIfRequested()
                }
                #endif
        }
    }
}

//
//  OutfloApp.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftData
import SwiftUI

/// The Outflo app entry point; shows the notification spike until the real root view lands.
@main
struct OutfloApp: App {
    // MARK: - Body

    var body: some Scene {
        WindowGroup {
            SpikeListView()
        }
        .modelContainer(for: SpikeRecord.self)
    }
}

//
//  OutfloApp.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import SwiftUI

/// The Outflo app entry point; shows a placeholder until the root view lands in Phase 4.
@main
struct OutfloApp: App {
    // MARK: - Constants

    /// The app's brand name, shown verbatim because it is not translated.
    private static let placeholderTitle = "Outflo"

    // MARK: - Body

    var body: some Scene {
        WindowGroup {
            Text(verbatim: Self.placeholderTitle)
        }
    }
}

//
//  ShortcutGuide.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import SwiftUI

/// The automation setup steps (spec 7.8), shared by the guide and onboarding.
enum ShortcutGuide {
    /// Every step, in order.
    static let steps: [LocalizedStringKey] = [
        "guide.step1", "guide.step2", "guide.step3", "guide.step4", "guide.step5", "guide.step6",
    ]

    /// Opens the Shortcuts app.
    static let shortcutsURL = URL(string: "shortcuts://")

    /// The SF Symbol showing a step's number, e.g. "1.circle.fill".
    static func numberSymbol(forStepAt index: Int) -> String {
        "\(index + 1).circle.fill"
    }
}

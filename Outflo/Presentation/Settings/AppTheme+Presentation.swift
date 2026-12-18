//
//  AppTheme+Presentation.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

extension AppTheme {
    /// The scheme forced at the root; nil follows the iPhone setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .light: .light
        case .dark: .dark
        case .system: nil
        }
    }

    /// The picker label.
    var titleKey: LocalizedStringKey {
        switch self {
        case .light: "theme.light"
        case .dark: "theme.dark"
        case .system: "theme.system"
        }
    }
}

extension AppLanguage {
    /// The picker label: each language's own name.
    var titleKey: LocalizedStringKey {
        switch self {
        case .english: "language.english"
        case .indonesian: "language.indonesian"
        }
    }
}

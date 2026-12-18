//
//  LoadSettings.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Reads the owner's preferences.
public struct LoadSettings: Sendable {
    private let settings: any SettingsRepository

    /// Creates the use case.
    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    /// Returns the stored settings, or the defaults.
    public func callAsFunction() -> AppSettings {
        settings.load()
    }
}

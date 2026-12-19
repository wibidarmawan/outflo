//
//  SaveSettings.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Stores the owner's preferences.
public struct SaveSettings: Sendable {
    private let settings: any SettingsRepository

    /// Creates the use case.
    public init(settings: any SettingsRepository) {
        self.settings = settings
    }

    /// Stores `newSettings`.
    public func callAsFunction(_ newSettings: AppSettings) {
        settings.save(newSettings)
    }
}

//
//  UserDefaultsSettingsRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

/// Stores the owner's preferences in UserDefaults; missing or unknown values fall back to the defaults.
public final class UserDefaultsSettingsRepository: SettingsRepository, @unchecked Sendable {
    private enum Key {
        static let language = "outflo.settings.language"
        static let theme = "outflo.settings.theme"
        static let summaryChartMode = "outflo.settings.summaryChartMode"
        static let hasCompletedOnboarding = "outflo.settings.hasCompletedOnboarding"
    }

    private let defaults: UserDefaults

    /// Creates the repository.
    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        let fallback = AppSettings.defaults
        return AppSettings(
            language: defaults.string(forKey: Key.language).flatMap(AppLanguage.init(rawValue:)) ?? fallback.language,
            theme: defaults.string(forKey: Key.theme).flatMap(AppTheme.init(rawValue:)) ?? fallback.theme,
            summaryChartMode: defaults.string(forKey: Key.summaryChartMode).flatMap(SummaryChartMode.init(rawValue:))
                ?? fallback.summaryChartMode,
            hasCompletedOnboarding: defaults.bool(forKey: Key.hasCompletedOnboarding)
        )
    }

    public func save(_ settings: AppSettings) {
        defaults.set(settings.language.rawValue, forKey: Key.language)
        defaults.set(settings.theme.rawValue, forKey: Key.theme)
        defaults.set(settings.summaryChartMode.rawValue, forKey: Key.summaryChartMode)
        defaults.set(settings.hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding)
    }
}

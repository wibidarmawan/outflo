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
        static let summaryKind = "outflo.settings.summaryKind"
        static let hasCompletedWalletSetup = "outflo.settings.hasCompletedWalletSetup"
        static let hasCompletedCategorySetup = "outflo.settings.hasCompletedCategorySetup"
        static let hidesAmounts = "outflo.settings.hidesAmounts"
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
            hasCompletedOnboarding: defaults.bool(forKey: Key.hasCompletedOnboarding),
            summaryKind: defaults.string(forKey: Key.summaryKind).flatMap(CategoryKind.init(rawValue:)) ?? fallback.summaryKind,
            hasCompletedWalletSetup: defaults.bool(forKey: Key.hasCompletedWalletSetup),
            hasCompletedCategorySetup: defaults.bool(forKey: Key.hasCompletedCategorySetup),
            hidesAmounts: defaults.bool(forKey: Key.hidesAmounts)
        )
    }

    public func save(_ settings: AppSettings) {
        defaults.set(settings.language.rawValue, forKey: Key.language)
        defaults.set(settings.theme.rawValue, forKey: Key.theme)
        defaults.set(settings.summaryChartMode.rawValue, forKey: Key.summaryChartMode)
        defaults.set(settings.hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding)
        defaults.set(settings.summaryKind.rawValue, forKey: Key.summaryKind)
        defaults.set(settings.hasCompletedWalletSetup, forKey: Key.hasCompletedWalletSetup)
        defaults.set(settings.hasCompletedCategorySetup, forKey: Key.hasCompletedCategorySetup)
        defaults.set(settings.hidesAmounts, forKey: Key.hidesAmounts)
    }
}

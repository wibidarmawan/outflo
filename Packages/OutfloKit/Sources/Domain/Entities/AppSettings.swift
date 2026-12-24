//
//  AppSettings.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// The owner's in-app preferences.
public struct AppSettings: Equatable, Sendable {
    public var language: AppLanguage
    public var theme: AppTheme
    public var summaryChartMode: SummaryChartMode
    public var hasCompletedOnboarding: Bool
    /// Whether Summary shows expenses or income.
    public var summaryKind: CategoryKind
    /// Whether the What's New wallet step is done.
    public var hasCompletedWalletSetup: Bool
    /// Whether the What's New category step is done.
    public var hasCompletedCategorySetup: Bool
    /// Whether Summary, Assets & Debts and Wallets show dots instead of amounts.
    public var hidesAmounts: Bool

    /// Creates settings.
    public init(
        language: AppLanguage,
        theme: AppTheme,
        summaryChartMode: SummaryChartMode,
        hasCompletedOnboarding: Bool,
        summaryKind: CategoryKind = .expense,
        hasCompletedWalletSetup: Bool = false,
        hasCompletedCategorySetup: Bool = false,
        hidesAmounts: Bool = false
    ) {
        self.language = language
        self.theme = theme
        self.summaryChartMode = summaryChartMode
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.summaryKind = summaryKind
        self.hasCompletedWalletSetup = hasCompletedWalletSetup
        self.hasCompletedCategorySetup = hasCompletedCategorySetup
        self.hidesAmounts = hidesAmounts
    }

    /// English, Dark, Categories chart, expenses, amounts visible, onboarding and wallet setup not completed.
    public static let defaults = AppSettings(
        language: .english,
        theme: .dark,
        summaryChartMode: .categories,
        hasCompletedOnboarding: false
    )
}

/// The language chosen in the app.
public enum AppLanguage: String, CaseIterable, Sendable {
    case english = "en"
    case indonesian = "id"
}

/// The appearance chosen in the app.
public enum AppTheme: String, CaseIterable, Sendable {
    case light, dark, system
}

/// Which chart the Summary tab shows.
public enum SummaryChartMode: String, CaseIterable, Sendable {
    case categories, daily
}

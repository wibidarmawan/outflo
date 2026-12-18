//
//  SettingsViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for the Settings tab: language, theme and the automation status.
@Observable
@MainActor
final class SettingsViewModel {
    // MARK: - State

    /// When the last myBCA notification arrived; nil if none has.
    private(set) var lastReceivedAt: Date?
    /// Non-transaction notifications that were dropped.
    private(set) var ignoredCount = 0
    /// True when the data store failed to open and records are kept in memory only.
    let storeFailed: Bool

    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let getIntakeStatus: GetIntakeStatus
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "SettingsViewModel")

    // MARK: - Init

    /// Creates the view model.
    init(settingsStore: AppSettingsStore, getIntakeStatus: GetIntakeStatus, storeFailed: Bool = false) {
        self.settingsStore = settingsStore
        self.getIntakeStatus = getIntakeStatus
        self.storeFailed = storeFailed
    }

    // MARK: - Preferences

    /// The in-app language; changing it applies at once.
    var language: AppLanguage {
        get { settingsStore.settings.language }
        set { settingsStore.update { $0.language = newValue } }
    }

    /// The appearance; changing it applies at once.
    var theme: AppTheme {
        get { settingsStore.settings.theme }
        set { settingsStore.update { $0.theme = newValue } }
    }

    // MARK: - Actions

    /// Reloads the automation status.
    func load() async {
        do {
            let status = try await getIntakeStatus()
            lastReceivedAt = status.lastReceivedAt
            ignoredCount = status.ignoredCount
        } catch {
            Self.logger.error("Intake status failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}

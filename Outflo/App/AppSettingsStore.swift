//
//  AppSettingsStore.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Observation

/// The owner's preferences, shared through the environment so language and theme apply at once.
@Observable
@MainActor
final class AppSettingsStore {
    /// The current settings.
    private(set) var settings: AppSettings
    @ObservationIgnored private let load: LoadSettings
    @ObservationIgnored private let save: SaveSettings

    /// Loads the stored settings.
    init(load: LoadSettings, save: SaveSettings) {
        settings = load()
        self.load = load
        self.save = save
    }

    /// Applies `change` and stores the result.
    func update(_ change: (inout AppSettings) -> Void) {
        change(&settings)
        save(settings)
    }

    /// Reads the stored settings again, after a restore changed them outside this store.
    func reload() {
        settings = load()
    }
}

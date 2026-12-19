//
//  SettingsViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct SettingsViewModelTests {
    private let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
    }

    private func makeStore() -> AppSettingsStore {
        let repository = UserDefaultsSettingsRepository(defaults: defaults)
        return AppSettingsStore(load: LoadSettings(settings: repository), save: SaveSettings(settings: repository))
    }

    private func makeViewModel(store: AppSettingsStore) -> SettingsViewModel {
        SettingsViewModel(
            settingsStore: store,
            getIntakeStatus: GetIntakeStatus(intakeStatus: UserDefaultsIntakeStatusRepository(defaults: defaults))
        )
    }

    @Test func defaultsAreEnglishAndDark() {
        let viewModel = makeViewModel(store: makeStore())

        #expect(viewModel.language == .english)
        #expect(viewModel.theme == .dark)
    }

    @Test func changingThemePersists() {
        let viewModel = makeViewModel(store: makeStore())

        viewModel.theme = .light

        #expect(makeStore().settings.theme == .light)
    }

    @Test func statusShowsNoNotificationsWhenNil() async {
        let viewModel = makeViewModel(store: makeStore())

        await viewModel.load()

        #expect(viewModel.lastReceivedAt == nil)
        #expect(viewModel.ignoredCount == 0)
    }
}

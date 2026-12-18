//
//  RootView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The four-tab shell; applies the chosen language and theme and shows onboarding on first run.
struct RootView: View {
    // MARK: - Properties

    private let settingsStore: AppSettingsStore
    @State private var rootViewModel: RootViewModel
    @State private var settingsViewModel: SettingsViewModel
    @State private var onboardingViewModel: OnboardingViewModel
    @Environment(\.scenePhase) private var scenePhase

    /// Creates the shell from the composition root.
    init(container: AppContainer, settingsStore: AppSettingsStore) {
        self.settingsStore = settingsStore
        _rootViewModel = State(initialValue: container.makeRootViewModel())
        _settingsViewModel = State(initialValue: container.makeSettingsViewModel(settingsStore: settingsStore))
        _onboardingViewModel = State(initialValue: container.makeOnboardingViewModel(settingsStore: settingsStore))
    }

    // MARK: - Body

    var body: some View {
        TabView {
            Tab("tab.summary", systemImage: "chart.pie.fill") {
                PlaceholderTabView(titleKey: "tab.summary", systemImage: "chart.pie.fill")
            }
            Tab("tab.review", systemImage: "checkmark.circle") {
                PlaceholderTabView(titleKey: "tab.review", systemImage: "checkmark.circle")
            }
            .badge(rootViewModel.pendingCount)
            Tab("tab.transactions", systemImage: "list.bullet") {
                PlaceholderTabView(titleKey: "tab.transactions", systemImage: "list.bullet")
            }
            Tab("tab.settings", systemImage: "gearshape") {
                SettingsView(viewModel: settingsViewModel)
            }
        }
        .fullScreenCover(isPresented: isShowingOnboarding) {
            OnboardingView(viewModel: onboardingViewModel)
                .appearance(settingsStore.settings)
        }
        .appearance(settingsStore.settings)
        .task {
            await rootViewModel.observeStoreChanges()
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await rootViewModel.refresh()
        }
    }

    // MARK: - Bindings

    private var isShowingOnboarding: Binding<Bool> {
        Binding(
            get: { !settingsStore.settings.hasCompletedOnboarding },
            set: { _ in }
        )
    }
}

// MARK: - Appearance

private extension View {
    /// Applies the chosen language, theme and the label-color tint (DESIGN.md "Label Tint Rule").
    func appearance(_ settings: AppSettings) -> some View {
        self
            .tint(.primary)
            .environment(\.locale, settings.language.locale)
            .preferredColorScheme(settings.theme.colorScheme)
    }
}

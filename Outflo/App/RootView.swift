//
//  RootView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The four tabs, in tab bar order.
enum AppTab: Hashable {
    case summary, review, transactions, settings
}

/// The four-tab shell; applies the chosen language and theme and shows onboarding on first run.
struct RootView: View {
    // MARK: - Properties

    private let container: AppContainer
    private let settingsStore: AppSettingsStore
    @State private var selectedTab = AppTab.summary
    @State private var rootViewModel: RootViewModel
    @State private var summaryViewModel: SummaryViewModel
    @State private var reviewViewModel: ReviewViewModel
    @State private var transactionsViewModel: TransactionsViewModel
    @State private var settingsViewModel: SettingsViewModel
    @State private var onboardingViewModel: OnboardingViewModel
    @Environment(\.scenePhase) private var scenePhase

    /// Creates the shell from the composition root.
    init(container: AppContainer, settingsStore: AppSettingsStore) {
        self.container = container
        self.settingsStore = settingsStore
        _rootViewModel = State(initialValue: container.makeRootViewModel())
        _summaryViewModel = State(initialValue: container.makeSummaryViewModel(settingsStore: settingsStore))
        _reviewViewModel = State(initialValue: container.makeReviewViewModel())
        _transactionsViewModel = State(initialValue: container.makeTransactionsViewModel())
        _settingsViewModel = State(initialValue: container.makeSettingsViewModel(settingsStore: settingsStore))
        _onboardingViewModel = State(initialValue: container.makeOnboardingViewModel(settingsStore: settingsStore))
    }

    // MARK: - Body

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("tab.summary", systemImage: "chart.pie.fill", value: AppTab.summary) {
                SummaryView(
                    viewModel: summaryViewModel,
                    makeTransactionsViewModel: container.makeCategoryTransactionsViewModel(scope:),
                    makeFormViewModel: makeFormViewModel,
                    openReview: { selectedTab = .review }
                )
            }
            Tab("tab.review", systemImage: "checkmark.circle", value: AppTab.review) {
                ReviewView(viewModel: reviewViewModel, makeFormViewModel: makeFormViewModel)
            }
            .badge(rootViewModel.pendingCount)
            Tab("tab.transactions", systemImage: "list.bullet", value: AppTab.transactions) {
                TransactionsView(viewModel: transactionsViewModel, makeFormViewModel: makeFormViewModel)
            }
            Tab("tab.settings", systemImage: "gearshape", value: AppTab.settings) {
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

    // MARK: - Factories

    /// Builds a form sheet's ViewModel in the language chosen now.
    private func makeFormViewModel(mode: TransactionFormViewModel.Mode) -> TransactionFormViewModel {
        container.makeTransactionFormViewModel(mode: mode, language: settingsStore.settings.language)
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

//
//  AppContainer+ViewModels.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

/// Builds the app's shared stores and per-feature ViewModels from the use cases.
extension AppContainer {
    /// The settings store shared through the environment.
    func makeSettingsStore() -> AppSettingsStore {
        AppSettingsStore(load: loadSettings, save: saveSettings)
    }

    /// The ViewModel behind the tab badge.
    func makeRootViewModel() -> RootViewModel {
        RootViewModel(getPendingCount: getPendingCount, storeChanges: StoreChangeSignal(), badgeUpdater: BadgeUpdater())
    }

    /// The Settings tab's ViewModel.
    func makeSettingsViewModel(settingsStore: AppSettingsStore) -> SettingsViewModel {
        SettingsViewModel(settingsStore: settingsStore, getIntakeStatus: getIntakeStatus, storeFailed: storeFailed)
    }

    /// The Summary tab's ViewModel.
    func makeSummaryViewModel(settingsStore: AppSettingsStore) -> SummaryViewModel {
        SummaryViewModel(
            getMonthlySummary: getMonthlySummary,
            getIntakeStatus: getIntakeStatus,
            settingsStore: settingsStore,
            changes: StoreChangeSignal(),
            storeFailed: storeFailed,
            calendar: calendar,
            now: now
        )
    }

    /// The ViewModel of a list a Summary slice, bar or row opens.
    func makeCategoryTransactionsViewModel(scope: TransactionScope) -> CategoryTransactionsViewModel {
        CategoryTransactionsViewModel(
            scope: scope,
            getTransactions: getTransactions,
            getCategories: getCategories,
            changes: StoreChangeSignal(),
            calendar: calendar
        )
    }

    /// The Review tab's ViewModel; it sets the icon badge after every change.
    func makeReviewViewModel() -> ReviewViewModel {
        ReviewViewModel(
            getPendingTransactions: getPendingTransactions,
            confirmTransaction: confirmTransaction,
            confirmAllPendingTransactions: confirmAllPendingTransactions,
            deleteTransaction: deleteTransaction,
            getCategories: getCategories,
            updateBadge: { count in await BadgeUpdater().refresh(pendingCount: count) },
            getPendingCount: getPendingCount,
            changes: StoreChangeSignal()
        )
    }

    /// The Transactions tab's ViewModel.
    func makeTransactionsViewModel() -> TransactionsViewModel {
        TransactionsViewModel(
            getTransactions: getTransactions,
            deleteTransaction: deleteTransaction,
            getCategories: getCategories,
            changes: StoreChangeSignal(),
            calendar: calendar,
            now: now
        )
    }

    /// The ViewModel of the add, edit or review sheet.
    /// - Parameter language: decides the amount's separators.
    func makeTransactionFormViewModel(mode: TransactionFormViewModel.Mode, language: AppLanguage) -> TransactionFormViewModel {
        TransactionFormViewModel(
            mode: mode,
            language: language,
            updateTransaction: updateTransaction,
            addManualTransaction: addManualTransaction,
            confirmTransaction: confirmTransaction,
            getCategories: getCategories,
            addCategory: addCategory,
            deleteCategory: deleteCategory,
            countCategoryTransactions: countCategoryTransactions,
            now: now
        )
    }

    /// The first-run walkthrough's ViewModel.
    func makeOnboardingViewModel(settingsStore: AppSettingsStore) -> OnboardingViewModel {
        OnboardingViewModel(settingsStore: settingsStore, requestBadgeAuthorization: { await BadgeUpdater().requestAuthorization() })
    }
}

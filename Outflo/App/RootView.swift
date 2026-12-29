//
//  RootView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The five tabs, in tab bar order.
enum AppTab: Hashable {
    case summary, transactions, assetsAndDebts, wallets, settings
}

/// The five-tab shell; applies the chosen language and theme, shows onboarding on first run and the wallet step once.
struct RootView: View {
    // MARK: - Properties

    private let container: AppContainer
    private let settingsStore: AppSettingsStore
    @State private var selectedTab = AppTab.summary
    /// Goes up after a restore, so every tab is built again at its root instead of showing a record that is gone.
    @State private var tabsGeneration = 0
    @State private var rootViewModel: RootViewModel
    @State private var summaryViewModel: SummaryViewModel
    @State private var receiptScanViewModel: ReceiptScanViewModel
    @State private var reviewViewModel: ReviewViewModel
    @State private var transactionsViewModel: TransactionsViewModel
    @State private var assetsAndDebtsViewModel: AssetsAndDebtsViewModel
    @State private var walletsViewModel: WalletsViewModel
    @State private var settingsViewModel: SettingsViewModel
    @State private var exportViewModel: ExportViewModel
    @State private var restoreViewModel: RestoreViewModel
    @State private var onboardingViewModel: OnboardingViewModel
    /// Apart from the one Settings uses: a shared one would open its screens both here and over onboarding.
    @State private var onboardingRestoreViewModel: RestoreViewModel
    @State private var whatsNewViewModel: WhatsNewViewModel
    @Environment(\.scenePhase) private var scenePhase

    /// Creates the shell from the composition root.
    init(container: AppContainer, settingsStore: AppSettingsStore) {
        self.container = container
        self.settingsStore = settingsStore
        _rootViewModel = State(initialValue: container.makeRootViewModel())
        _summaryViewModel = State(initialValue: container.makeSummaryViewModel(settingsStore: settingsStore))
        _receiptScanViewModel = State(initialValue: container.makeReceiptScanViewModel())
        _reviewViewModel = State(initialValue: container.makeReviewViewModel())
        _transactionsViewModel = State(initialValue: container.makeTransactionsViewModel())
        _assetsAndDebtsViewModel = State(initialValue: container.makeAssetsAndDebtsViewModel(settingsStore: settingsStore))
        _walletsViewModel = State(initialValue: container.makeWalletsViewModel(settingsStore: settingsStore))
        _settingsViewModel = State(initialValue: container.makeSettingsViewModel(settingsStore: settingsStore))
        _exportViewModel = State(initialValue: container.makeExportViewModel())
        _restoreViewModel = State(initialValue: container.makeRestoreViewModel(settingsStore: settingsStore))
        _onboardingViewModel = State(initialValue: container.makeOnboardingViewModel(settingsStore: settingsStore))
        _onboardingRestoreViewModel = State(initialValue: container.makeRestoreViewModel(settingsStore: settingsStore))
        _whatsNewViewModel = State(
            initialValue: container.makeWhatsNewViewModel(settingsStore: settingsStore, language: settingsStore.settings.language)
        )
    }

    // MARK: - Body

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("tab.summary", systemImage: "chart.pie.fill", value: AppTab.summary) {
                SummaryView(
                    viewModel: summaryViewModel,
                    scanViewModel: receiptScanViewModel,
                    reviewCounts: rootViewModel.reviewCounts,
                    makeTransactionsViewModel: container.makeCategoryTransactionsViewModel(scope:expectsFilter:),
                    makeFormViewModel: makeFormViewModel,
                    makeReviewView: makeReviewView
                )
            }
            .badge(rootViewModel.reviewCounts.waiting)
            Tab("tab.transactions", systemImage: "list.bullet", value: AppTab.transactions) {
                TransactionsView(
                    viewModel: transactionsViewModel,
                    reviewCounts: rootViewModel.reviewCounts,
                    makeFormViewModel: makeFormViewModel,
                    makeReviewView: makeReviewView
                )
            }
            Tab("tab.assets", systemImage: "square.stack.3d.up", value: AppTab.assetsAndDebts) {
                AssetsAndDebtsView(viewModel: assetsAndDebtsViewModel, sheets: assetSheets)
            }
            Tab("tab.wallets", systemImage: "wallet.bifold", value: AppTab.wallets) {
                WalletsView(
                    viewModel: walletsViewModel,
                    makeAddWalletViewModel: makeAddWalletViewModel,
                    makeDetailViewModel: makeWalletDetailViewModel,
                    makeFormViewModel: makeFormViewModel
                )
            }
            Tab("tab.settings", systemImage: "gearshape", value: AppTab.settings) {
                SettingsView(
                    viewModel: settingsViewModel,
                    exportViewModel: exportViewModel,
                    restoreViewModel: restoreViewModel,
                    makeCategorySettingsViewModel: makeCategorySettingsViewModel
                )
            }
        }
        .id(tabsGeneration)
        .overlay {
            if receiptScanViewModel.isBusy {
                ReceiptReadingOverlay()
            }
        }
        .fullScreenCover(isPresented: isShowingOnboarding) {
            OnboardingView(
                viewModel: onboardingViewModel,
                restoreViewModel: onboardingRestoreViewModel,
                makeAddWalletViewModel: makeAddWalletViewModel,
                onRestored: showRestoredData
            )
            .appearance(settingsStore.settings)
        }
        .fullScreenCover(isPresented: isShowingWhatsNew) {
            WhatsNewView(viewModel: whatsNewViewModel)
                .appearance(settingsStore.settings)
        }
        // Outside the tabs' id, so its messages stay while the tabs are built again.
        .restoreFlow(viewModel: restoreViewModel, onRestored: showRestoredData)
        .appearance(settingsStore.settings)
        .task {
            await rootViewModel.observeStoreChanges()
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await settleData()
            await rootViewModel.refresh()
        }
        // Review isn't on screen to load itself; without this it would open on the last visit's queue.
        .task(id: rootViewModel.reviewCounts) {
            await reviewViewModel.load()
        }
    }

    // MARK: - Actions

    /// Returns every tab to its root and reloads what doesn't reload by itself; the selected tab stays.
    private func showRestoredData() async {
        tabsGeneration += 1
        // Tries again when the restore couldn't keep the safety copy, so its row shows the right date.
        await settleData()
        exportViewModel.load()
        await rootViewModel.refresh()
        // The counts can be the same while the rows differ, and then the task on them doesn't run.
        await reviewViewModel.load()
    }

    /// Settles an interrupted restore, then finishes the category migration unless one is still left to settle.
    private func settleData() async {
        let isSettled = await container.settleInterruptedRestore()
        settingsStore.reload()
        // After a crash the walkthrough opens before its restore is settled, so it still offers the steps that are done.
        if settingsStore.settings.hasCompletedCategorySetup, !onboardingViewModel.isFinished {
            onboardingViewModel.continueAfterRestore()
        }
        if isSettled {
            await container.finishCategoryMigrationIfNeeded()
        }
    }

    // MARK: - Factories

    /// Builds the Review screen for Summary or Transactions; both share one ViewModel, so a second visit shows its rows at once.
    private func makeReviewView() -> ReviewView {
        ReviewView(viewModel: reviewViewModel, makeFormViewModel: makeFormViewModel)
    }

    /// Builds a form sheet's ViewModel in the language chosen now.
    private func makeFormViewModel(mode: TransactionFormViewModel.Mode) -> TransactionFormViewModel {
        container.makeTransactionFormViewModel(mode: mode, language: settingsStore.settings.language)
    }

    /// Builds the ViewModels of the Assets & Debts sheets, each in the language chosen when it opens.
    private var assetSheets: AssetSheetFactory {
        AssetSheetFactory(
            makeDebtForm: { debt, payments in
                container.makeDebtFormViewModel(debt: debt, payments: payments, language: settingsStore.settings.language)
            },
            makeDebtPayment: { container.makeDebtPaymentViewModel(debt: $0, language: settingsStore.settings.language) },
            makeMoneyOwedForm: { container.makeMoneyOwedFormViewModel(moneyOwed: $0, language: settingsStore.settings.language) },
            makeMoneyReceived: { container.makeMoneyReceivedViewModel(moneyOwed: $0, language: settingsStore.settings.language) },
            makeFixedAssetForm: { container.makeFixedAssetFormViewModel(asset: $0, language: settingsStore.settings.language) }
        )
    }

    /// Builds the Add Wallet sheet's ViewModel in the language chosen now.
    private func makeAddWalletViewModel() -> AddWalletViewModel {
        container.makeAddWalletViewModel(language: settingsStore.settings.language)
    }

    /// Builds a wallet screen's ViewModel in the language chosen now.
    private func makeWalletDetailViewModel(walletID: UUID) -> WalletDetailViewModel {
        container.makeWalletDetailViewModel(
            walletID: walletID,
            language: settingsStore.settings.language,
            settingsStore: settingsStore
        )
    }

    /// Builds Settings → Categories' ViewModel in the language chosen now.
    private func makeCategorySettingsViewModel() -> CategorySettingsViewModel {
        container.makeCategorySettingsViewModel(language: settingsStore.settings.language)
    }

    // MARK: - Bindings

    private var isShowingOnboarding: Binding<Bool> {
        Binding(
            get: { !settingsStore.settings.hasCompletedOnboarding },
            set: { _ in }
        )
    }

    /// Read-only, like onboarding: the cover closes only once the wallet step has finished.
    private var isShowingWhatsNew: Binding<Bool> {
        Binding(
            get: { whatsNewViewModel.isNeeded },
            set: { _ in }
        )
    }
}

// MARK: - Appearance

private extension View {
    /// Applies the chosen language, theme, the blue accent tint and the text size limit.
    func appearance(_ settings: AppSettings) -> some View {
        self
            .tint(.accentColor)
            .environment(\.locale, settings.language.locale)
            .preferredColorScheme(settings.theme.colorScheme)
            .limitedTextSize()
    }
}

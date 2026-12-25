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
    @State private var rootViewModel: RootViewModel
    @State private var summaryViewModel: SummaryViewModel
    @State private var receiptScanViewModel: ReceiptScanViewModel
    @State private var reviewViewModel: ReviewViewModel
    @State private var transactionsViewModel: TransactionsViewModel
    @State private var assetsAndDebtsViewModel: AssetsAndDebtsViewModel
    @State private var walletsViewModel: WalletsViewModel
    @State private var settingsViewModel: SettingsViewModel
    @State private var exportViewModel: ExportViewModel
    @State private var onboardingViewModel: OnboardingViewModel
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
        _onboardingViewModel = State(initialValue: container.makeOnboardingViewModel(settingsStore: settingsStore))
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
                    makeTransactionsViewModel: container.makeCategoryTransactionsViewModel(scope:),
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
                    makeCategorySettingsViewModel: makeCategorySettingsViewModel
                )
            }
        }
        .overlay {
            if receiptScanViewModel.isBusy {
                ReceiptReadingOverlay()
            }
        }
        .fullScreenCover(isPresented: isShowingOnboarding) {
            OnboardingView(viewModel: onboardingViewModel, makeAddWalletViewModel: makeAddWalletViewModel)
                .appearance(settingsStore.settings)
        }
        .fullScreenCover(isPresented: isShowingWhatsNew) {
            WhatsNewView(viewModel: whatsNewViewModel)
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
            await container.finishCategoryMigrationIfNeeded()
            await rootViewModel.refresh()
        }
        // Review isn't on screen to load itself; without this it would open on the last visit's queue.
        .task(id: rootViewModel.reviewCounts) {
            await reviewViewModel.load()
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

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

    /// The ViewModel behind the tab badge and the row that opens Review.
    func makeRootViewModel() -> RootViewModel {
        RootViewModel(getReviewCounts: getReviewCounts, storeChanges: StoreChangeSignal(), badgeUpdater: BadgeUpdater())
    }

    /// The Settings tab's ViewModel.
    func makeSettingsViewModel(settingsStore: AppSettingsStore) -> SettingsViewModel {
        SettingsViewModel(settingsStore: settingsStore, getIntakeStatus: getIntakeStatus, storeFailed: storeFailed)
    }

    /// The ViewModel behind Settings → Data.
    func makeExportViewModel() -> ExportViewModel {
        ExportViewModel(
            exportBackup: exportBackup,
            recordExport: recordExport,
            getBackupStatus: getBackupStatus,
            storeFailed: storeFailed,
            calendar: calendar,
            now: now
        )
    }

    /// A new ViewModel for one place that restores data; Settings and onboarding each keep their own.
    func makeRestoreViewModel(settingsStore: AppSettingsStore) -> RestoreViewModel {
        RestoreViewModel(
            previewRestore: previewRestore,
            restoreBackup: restoreBackup,
            settingsStore: settingsStore,
            changes: StoreChangeSignal(),
            readFile: { try await BackupFileReader().contents(of: $0) },
            storeFailed: storeFailed
        )
    }

    /// The Settings → Categories screen's ViewModel.
    func makeCategorySettingsViewModel(language: AppLanguage) -> CategorySettingsViewModel {
        CategorySettingsViewModel(
            language: language,
            getCategories: getCategories,
            addCategory: addCategory,
            deleteCategory: deleteCategory,
            countCategoryTransactions: countCategoryTransactions,
            applyCategoryPresets: applyCategoryPresets,
            getCategoryRules: getCategoryRules,
            rememberCategoryRule: rememberCategoryRule,
            deleteCategoryRule: deleteCategoryRule,
            changes: StoreChangeSignal()
        )
    }

    /// The Summary tab's ViewModel.
    func makeSummaryViewModel(settingsStore: AppSettingsStore) -> SummaryViewModel {
        SummaryViewModel(
            getMonthlySummary: getMonthlySummary,
            settingsStore: settingsStore,
            changes: StoreChangeSignal(),
            storeFailed: storeFailed,
            calendar: calendar,
            now: now
        )
    }

    /// The ViewModel of a list a Summary slice, bar or row opens.
    /// - Parameter expectsFilter: whether the opened day has several categories.
    func makeCategoryTransactionsViewModel(scope: TransactionScope, expectsFilter: Bool) -> CategoryTransactionsViewModel {
        CategoryTransactionsViewModel(
            scope: scope,
            expectsFilter: expectsFilter,
            getTransactions: getTransactions,
            getCategories: getCategories,
            getWallets: getWallets,
            filterByCategory: filterByCategory,
            changes: StoreChangeSignal(),
            calendar: calendar
        )
    }

    /// The Review screen's ViewModel; it sets the icon badge after every change.
    func makeReviewViewModel() -> ReviewViewModel {
        ReviewViewModel(
            getPendingTransactions: getPendingTransactions,
            confirmTransaction: confirmTransaction,
            confirmAllPendingTransactions: confirmAllPendingTransactions,
            deleteTransaction: deleteTransaction,
            findTransferMatches: findTransferMatches,
            mergeTransferMatch: mergeTransferMatch,
            dismissTransferMatch: dismissTransferMatch,
            deletePendingPromos: deletePendingPromos,
            getCategories: getCategories,
            getWallets: getWallets,
            getMoneyOwed: getMoneyOwed,
            updateBadge: { count in await BadgeUpdater().refresh(pendingCount: count) },
            getReviewCounts: getReviewCounts,
            changes: StoreChangeSignal()
        )
    }

    /// The Transactions tab's ViewModel.
    func makeTransactionsViewModel() -> TransactionsViewModel {
        TransactionsViewModel(
            getTransactions: getTransactions,
            deleteTransaction: deleteTransaction,
            getCategories: getCategories,
            getWallets: getWallets,
            getMoneyOwed: getMoneyOwed,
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
            addTransfer: addTransfer,
            saveMoneyOwedTransfer: saveMoneyOwedTransfer,
            getMoneyOwed: getMoneyOwed,
            confirmTransaction: confirmTransaction,
            getCategories: getCategories,
            getWallets: getWallets,
            addCategory: addCategory,
            deleteCategory: deleteCategory,
            countCategoryTransactions: countCategoryTransactions,
            suggestCategoryRule: suggestCategoryRule,
            rememberCategoryRule: rememberCategoryRule,
            countRuleMatches: countRuleMatches,
            applyCategoryRuleToPending: applyCategoryRuleToPending,
            findReceiptMatch: findReceiptMatch,
            mergeReceipt: mergeReceipt,
            mergeScannedTransfer: mergeScannedTransfer,
            now: now
        )
    }

    /// The ViewModel that reads captured receipts for the transaction form.
    func makeReceiptScanViewModel() -> ReceiptScanViewModel {
        ReceiptScanViewModel(readReceipt: readReceipt)
    }

    /// The Assets & Debts tab's ViewModel.
    func makeAssetsAndDebtsViewModel(settingsStore: AppSettingsStore) -> AssetsAndDebtsViewModel {
        AssetsAndDebtsViewModel(
            getDebts: getDebts,
            getDebtPayments: getDebtPayments,
            deleteDebt: deleteDebt,
            getMoneyOwed: getMoneyOwed,
            deleteMoneyOwed: deleteMoneyOwed,
            getFixedAssets: getFixedAssets,
            deleteFixedAsset: deleteFixedAsset,
            settingsStore: settingsStore,
            changes: StoreChangeSignal(),
            calendar: calendar,
            now: now
        )
    }

    /// The ViewModel of the sheet that adds or edits a debt.
    /// - Parameters:
    ///   - debt: the debt to edit; nil adds one.
    ///   - payments: the debt's payments, the last recorded first.
    ///   - language: decides the amounts' separators.
    func makeDebtFormViewModel(debt: Debt?, payments: [DebtPayment] = [], language: AppLanguage) -> DebtFormViewModel {
        DebtFormViewModel(
            debt: debt,
            payments: payments,
            language: language,
            addDebt: addDebt,
            updateDebt: updateDebt,
            deleteDebt: deleteDebt,
            undoLastDebtPayment: undoLastDebtPayment,
            calendar: calendar,
            now: now
        )
    }

    /// The ViewModel that records a payment on a debt.
    /// - Parameter language: decides the amount's separators.
    func makeDebtPaymentViewModel(debt: Debt, language: AppLanguage) -> DebtPaymentViewModel {
        DebtPaymentViewModel(debt: debt, language: language, recordDebtPayment: recordDebtPayment, calendar: calendar, now: now)
    }

    /// The ViewModel of the sheet that adds or edits money owed to the owner.
    /// - Parameters:
    ///   - moneyOwed: the item to edit; nil adds one.
    ///   - language: decides the amount's separators.
    func makeMoneyOwedFormViewModel(moneyOwed: MoneyOwed?, language: AppLanguage) -> MoneyOwedFormViewModel {
        MoneyOwedFormViewModel(
            moneyOwed: moneyOwed,
            language: language,
            addMoneyOwed: addMoneyOwed,
            updateMoneyOwed: updateMoneyOwed,
            deleteMoneyOwed: deleteMoneyOwed,
            calendar: calendar,
            now: now
        )
    }

    /// The ViewModel that records money that came back.
    /// - Parameter language: decides the amount's separators.
    func makeMoneyReceivedViewModel(moneyOwed: MoneyOwed, language: AppLanguage) -> MoneyReceivedViewModel {
        MoneyReceivedViewModel(
            moneyOwed: moneyOwed,
            language: language,
            recordMoneyReceived: recordMoneyReceived,
            calendar: calendar
        )
    }

    /// The ViewModel of the sheet that adds or edits a fixed asset.
    /// - Parameters:
    ///   - asset: the asset to edit; nil adds one.
    ///   - language: decides the amounts' separators.
    func makeFixedAssetFormViewModel(asset: FixedAsset?, language: AppLanguage) -> FixedAssetFormViewModel {
        FixedAssetFormViewModel(
            asset: asset,
            language: language,
            addFixedAsset: addFixedAsset,
            updateFixedAsset: updateFixedAsset,
            deleteFixedAsset: deleteFixedAsset,
            calendar: calendar,
            now: now
        )
    }

    /// The Wallets tab's ViewModel.
    func makeWalletsViewModel(settingsStore: AppSettingsStore) -> WalletsViewModel {
        WalletsViewModel(getWalletBalances: getWalletBalances, settingsStore: settingsStore, changes: StoreChangeSignal())
    }

    /// The ViewModel of one wallet's screen.
    /// - Parameter language: decides the adjusted balance's separators.
    func makeWalletDetailViewModel(
        walletID: UUID,
        language: AppLanguage,
        settingsStore: AppSettingsStore
    ) -> WalletDetailViewModel {
        WalletDetailViewModel(
            walletID: walletID,
            language: language,
            getWalletBalances: getWalletBalances,
            getWalletTransactions: getWalletTransactions,
            getCategories: getCategories,
            getWallets: getWallets,
            getMoneyOwed: getMoneyOwed,
            adjustWalletBalance: adjustWalletBalance,
            renameWallet: renameWallet,
            updateWalletSourceApps: updateWalletSourceApps,
            deleteWallet: deleteWallet,
            settingsStore: settingsStore,
            changes: StoreChangeSignal(),
            calendar: calendar
        )
    }

    /// The Add Wallet sheet's ViewModel.
    /// - Parameter language: decides the balance's separators.
    func makeAddWalletViewModel(language: AppLanguage) -> AddWalletViewModel {
        AddWalletViewModel(language: language, addWallet: addWallet)
    }

    /// The one-time What's New update flow's ViewModel.
    /// - Parameter language: decides the balance's separators.
    func makeWhatsNewViewModel(settingsStore: AppSettingsStore, language: AppLanguage) -> WhatsNewViewModel {
        WhatsNewViewModel(
            language: language,
            settingsStore: settingsStore,
            migrateToWallets: migrateToWallets,
            applyCategoryPresets: applyCategoryPresets,
            storeFailed: storeFailed
        )
    }

    /// The first-run walkthrough's ViewModel.
    func makeOnboardingViewModel(settingsStore: AppSettingsStore) -> OnboardingViewModel {
        OnboardingViewModel(
            settingsStore: settingsStore,
            getWallets: getWallets,
            applyCategoryPresets: applyCategoryPresets,
            settleInterruptedRestore: settleInterruptedRestore,
            requestBadgeAuthorization: { await BadgeUpdater().requestAuthorization() },
            storeFailed: storeFailed
        )
    }
}

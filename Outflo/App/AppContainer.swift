//
//  AppContainer.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import os
import SwiftData

/// Composition root shared by the app and the App Intent: builds repositories and use cases once.
@MainActor
final class AppContainer {
    // MARK: - Shared

    /// The container on the real store, or on an in-memory store when the file store cannot open.
    static let shared = makeShared()

    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "AppContainer")
    private static let appVersionKey = "CFBundleShortVersionString"

    // MARK: - Properties

    /// True when the file store failed to open and data lives in memory only (shown in Settings and Summary).
    let storeFailed: Bool
    /// The clock used for new records and for notifications that arrive without a date.
    let now: @Sendable () -> Date
    /// Decides month and day boundaries for every screen.
    let calendar: Calendar

    let logTransactionFromNotification: LogTransactionFromNotification
    let getPendingTransactions: GetPendingTransactions
    let getReviewCounts: GetReviewCounts
    let confirmTransaction: ConfirmTransaction
    let confirmAllPendingTransactions: ConfirmAllPendingTransactions
    let updateTransaction: UpdateTransaction
    let deleteTransaction: DeleteTransaction
    let addManualTransaction: AddManualTransaction
    let getTransactions: GetTransactions
    let filterByCategory: FilterByCategory
    let getCategories: GetCategories
    let addCategory: AddCategory
    let deleteCategory: DeleteCategory
    let countCategoryTransactions: CountCategoryTransactions
    let applyCategoryPresets: ApplyCategoryPresets
    let suggestCategoryRule: SuggestCategoryRule
    let rememberCategoryRule: RememberCategoryRule
    let countRuleMatches: CountRuleMatches
    let applyCategoryRuleToPending: ApplyCategoryRuleToPending
    let getCategoryRules: GetCategoryRules
    let deleteCategoryRule: DeleteCategoryRule
    let loadSettings: LoadSettings
    let saveSettings: SaveSettings
    let getIntakeStatus: GetIntakeStatus
    let getMonthlySummary: GetMonthlySummary
    let addWallet: AddWallet
    let renameWallet: RenameWallet
    let deleteWallet: DeleteWallet
    let getWallets: GetWallets
    let getWalletBalances: GetWalletBalances
    let getWalletTransactions: GetWalletTransactions
    let adjustWalletBalance: AdjustWalletBalance
    let addTransfer: AddTransfer
    let saveMoneyOwedTransfer: SaveMoneyOwedTransfer
    let readReceipt: ReadReceipt
    let findReceiptMatch: FindReceiptMatch
    let mergeReceipt: MergeReceipt
    let mergeScannedTransfer: MergeScannedTransfer
    let findTransferMatches: FindTransferMatches
    let mergeTransferMatch: MergeTransferMatch
    let dismissTransferMatch: DismissTransferMatch
    let deletePendingPromos: DeletePendingPromos
    let updateWalletSourceApps: UpdateWalletSourceApps
    let migrateToWallets: MigrateToWallets
    let getDebts: GetDebts
    let addDebt: AddDebt
    let updateDebt: UpdateDebt
    let recordDebtPayment: RecordDebtPayment
    let getDebtPayments: GetDebtPayments
    let undoLastDebtPayment: UndoLastDebtPayment
    let deleteDebt: DeleteDebt
    let getMoneyOwed: GetMoneyOwed
    let addMoneyOwed: AddMoneyOwed
    let updateMoneyOwed: UpdateMoneyOwed
    let recordMoneyReceived: RecordMoneyReceived
    let deleteMoneyOwed: DeleteMoneyOwed
    let getFixedAssets: GetFixedAssets
    let addFixedAsset: AddFixedAsset
    let updateFixedAsset: UpdateFixedAsset
    let deleteFixedAsset: DeleteFixedAsset
    let exportBackup: ExportBackup
    let recordExport: RecordExport
    let getBackupStatus: GetBackupStatus
    let previewRestore: PreviewRestore
    let restoreBackup: RestoreBackup

    private let settleRestore: SettleInterruptedRestore
    /// Intake, export, restore and the category migration share it, so none sees another's half-finished work.
    private let storeQueue: SerialQueue

    // MARK: - Init

    /// Wires every use case to repositories on `store` and `defaults`.
    /// - Parameters:
    ///   - storeFailed: true when `store` is the in-memory fallback.
    ///   - calendar: decides month and day boundaries (the device time zone by default, following changes).
    ///   - receiptTextRecognizer: reads the text of scanned receipts; injected for tests.
    ///   - safetyCopyDirectory: keeps the data from before the last restore; tests pass their own.
    ///   - now: the clock; injected for tests.
    init(
        store: ModelContainer,
        defaults: UserDefaults,
        storeFailed: Bool = false,
        calendar: Calendar = .autoupdatingCurrent,
        receiptTextRecognizer: any ReceiptTextRecognizing = VisionReceiptTextRecognizer(),
        safetyCopyDirectory: URL = .applicationSupportDirectory.appending(path: "SafetyCopy"),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        let transactions = SwiftDataTransactionRepository(modelContainer: store)
        let categories = SwiftDataCategoryRepository(modelContainer: store)
        let categoryRules = SwiftDataCategoryRuleRepository(modelContainer: store)
        let wallets = SwiftDataWalletRepository(modelContainer: store)
        let debts = SwiftDataDebtRepository(modelContainer: store)
        let moneyOwed = SwiftDataMoneyOwedRepository(modelContainer: store)
        let fixedAssets = SwiftDataFixedAssetRepository(modelContainer: store)
        let settings = UserDefaultsSettingsRepository(defaults: defaults)
        let intakeStatus = UserDefaultsIntakeStatusRepository(defaults: defaults)
        let transferDismissals = UserDefaultsTransferDismissalRepository(defaults: defaults)
        let findTransferMatches = FindTransferMatches(transactions: transactions, dismissals: transferDismissals)
        let exportHistory = UserDefaultsExportHistoryRepository(defaults: defaults)
        let records = SwiftDataRecordsRepository(modelContainer: store)
        let backupCoder = JSONBackupCoder()
        let safetyCopies = FileSafetyCopyStore(directory: safetyCopyDirectory)
        let appVersion = Bundle.main.object(forInfoDictionaryKey: Self.appVersionKey) as? String ?? ""
        let storeQueue = SerialQueue()

        self.storeFailed = storeFailed
        self.now = now
        self.calendar = calendar
        self.storeQueue = storeQueue
        logTransactionFromNotification = LogTransactionFromNotification(
            transactions: transactions,
            categories: categories,
            categoryRules: categoryRules,
            wallets: wallets,
            intakeStatus: intakeStatus,
            bankParsers: [BCANotificationParser()],
            genericReader: GenericNotificationReader(),
            now: now,
            queue: storeQueue
        )
        getPendingTransactions = GetPendingTransactions(transactions: transactions)
        getReviewCounts = GetReviewCounts(transactions: transactions)
        confirmTransaction = ConfirmTransaction(transactions: transactions)
        confirmAllPendingTransactions = ConfirmAllPendingTransactions(
            transactions: transactions,
            findTransferMatches: findTransferMatches
        )
        updateTransaction = UpdateTransaction(transactions: transactions, categories: categories, moneyOwed: moneyOwed)
        deleteTransaction = DeleteTransaction(transactions: transactions, moneyOwed: moneyOwed)
        addManualTransaction = AddManualTransaction(transactions: transactions, categories: categories, now: now)
        getTransactions = GetTransactions(transactions: transactions, calendar: calendar)
        filterByCategory = FilterByCategory()
        getCategories = GetCategories(categories: categories)
        addCategory = AddCategory(categories: categories)
        deleteCategory = DeleteCategory(categories: categories, transactions: transactions, rules: categoryRules)
        countCategoryTransactions = CountCategoryTransactions(transactions: transactions)
        applyCategoryPresets = ApplyCategoryPresets(categories: categories, transactions: transactions)
        suggestCategoryRule = SuggestCategoryRule(rules: categoryRules)
        rememberCategoryRule = RememberCategoryRule(rules: categoryRules, categories: categories)
        countRuleMatches = CountRuleMatches(transactions: transactions)
        applyCategoryRuleToPending = ApplyCategoryRuleToPending(transactions: transactions)
        getCategoryRules = GetCategoryRules(rules: categoryRules)
        deleteCategoryRule = DeleteCategoryRule(rules: categoryRules)
        loadSettings = LoadSettings(settings: settings)
        saveSettings = SaveSettings(settings: settings)
        getIntakeStatus = GetIntakeStatus(intakeStatus: intakeStatus)
        getMonthlySummary = GetMonthlySummary(transactions: transactions, categories: categories, calendar: calendar, now: now)
        addWallet = AddWallet(wallets: wallets, now: now)
        renameWallet = RenameWallet(wallets: wallets)
        deleteWallet = DeleteWallet(wallets: wallets, transactions: transactions)
        getWallets = GetWallets(wallets: wallets)
        getWalletBalances = GetWalletBalances(wallets: wallets, transactions: transactions)
        getWalletTransactions = GetWalletTransactions(transactions: transactions)
        adjustWalletBalance = AdjustWalletBalance(wallets: wallets, transactions: transactions, now: now)
        addTransfer = AddTransfer(transactions: transactions, wallets: wallets, now: now)
        saveMoneyOwedTransfer = SaveMoneyOwedTransfer(transactions: transactions, moneyOwed: moneyOwed, wallets: wallets, now: now)
        readReceipt = ReadReceipt(
            recognizer: receiptTextRecognizer,
            extract: ExtractReceipt(calendar: calendar, now: now),
            categories: categories,
            rules: categoryRules
        )
        findReceiptMatch = FindReceiptMatch(transactions: transactions)
        mergeReceipt = MergeReceipt(transactions: transactions, categories: categories)
        mergeScannedTransfer = MergeScannedTransfer(transactions: transactions, wallets: wallets)
        self.findTransferMatches = findTransferMatches
        mergeTransferMatch = MergeTransferMatch(transactions: transactions, categories: categories)
        dismissTransferMatch = DismissTransferMatch(dismissals: transferDismissals)
        deletePendingPromos = DeletePendingPromos(transactions: transactions)
        updateWalletSourceApps = UpdateWalletSourceApps(wallets: wallets)
        migrateToWallets = MigrateToWallets(wallets: wallets, transactions: transactions, now: now)
        getDebts = GetDebts(debts: debts, calendar: calendar)
        addDebt = AddDebt(debts: debts, calendar: calendar, now: now)
        updateDebt = UpdateDebt(debts: debts, calendar: calendar)
        recordDebtPayment = RecordDebtPayment(debts: debts, calendar: calendar, now: now)
        getDebtPayments = GetDebtPayments(debts: debts)
        undoLastDebtPayment = UndoLastDebtPayment(debts: debts, calendar: calendar)
        deleteDebt = DeleteDebt(debts: debts)
        getMoneyOwed = GetMoneyOwed(moneyOwed: moneyOwed, transactions: transactions, calendar: calendar)
        addMoneyOwed = AddMoneyOwed(moneyOwed: moneyOwed, calendar: calendar, now: now)
        updateMoneyOwed = UpdateMoneyOwed(moneyOwed: moneyOwed, transactions: transactions, calendar: calendar)
        recordMoneyReceived = RecordMoneyReceived(moneyOwed: moneyOwed, transactions: transactions)
        deleteMoneyOwed = DeleteMoneyOwed(moneyOwed: moneyOwed)
        getFixedAssets = GetFixedAssets(fixedAssets: fixedAssets)
        addFixedAsset = AddFixedAsset(fixedAssets: fixedAssets, calendar: calendar, now: now)
        updateFixedAsset = UpdateFixedAsset(fixedAssets: fixedAssets, calendar: calendar, now: now)
        deleteFixedAsset = DeleteFixedAsset(fixedAssets: fixedAssets)
        exportBackup = ExportBackup(
            records: records,
            dismissals: transferDismissals,
            coder: backupCoder,
            queue: storeQueue,
            appVersion: appVersion,
            now: now
        )
        recordExport = RecordExport(history: exportHistory, now: now)
        getBackupStatus = GetBackupStatus(history: exportHistory, safetyCopies: safetyCopies)
        previewRestore = PreviewRestore(
            records: records,
            dismissals: transferDismissals,
            coder: backupCoder,
            safetyCopies: safetyCopies,
            settings: settings,
            queue: storeQueue,
            appVersion: appVersion,
            now: now
        )
        restoreBackup = RestoreBackup(
            records: records,
            dismissals: transferDismissals,
            coder: backupCoder,
            safetyCopies: safetyCopies,
            settings: settings,
            queue: storeQueue,
            appVersion: appVersion,
            now: now
        )
        settleRestore = SettleInterruptedRestore(
            records: records,
            dismissals: transferDismissals,
            coder: backupCoder,
            safetyCopies: safetyCopies,
            settings: settings,
            queue: storeQueue,
            appVersion: appVersion,
            now: now
        )
    }

    // MARK: - Intake

    /// Logs a notification for the App Intent, refusing while only the in-memory store is open.
    /// An interrupted restore is settled first: a new record would make unreplaced data look replaced.
    /// - Throws: `StoreUnavailableError` instead of keeping a record that would vanish with the process.
    func logNotification(_ notification: IncomingNotification) async throws -> IntakeResult {
        guard !storeFailed else {
            throw StoreUnavailableError()
        }
        await settleInterruptedRestore()
        return try await logTransactionFromNotification(notification)
    }

    // MARK: - Interrupted restore

    /// Finishes or forgets a restore the app did not live to complete; a failure is logged and waits for the next call.
    /// Does nothing while only the in-memory store is open, whose data says nothing about the restore.
    /// - Returns: whether no restore is left to settle; only then may the category migration change the data.
    @discardableResult
    func settleInterruptedRestore() async -> Bool {
        guard !storeFailed else {
            return false
        }
        do {
            try await settleRestore()
            return true
        } catch {
            Self.logger.error("Settling a restore failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    // MARK: - Category migration

    /// Once the category step is done, moves myBCA categories that intake created during it into the presets.
    /// Idempotent and cheap when none are left, so it runs on every activation; a failure waits for the next one.
    func finishCategoryMigrationIfNeeded() async {
        guard !storeFailed, loadSettings().hasCompletedCategorySetup else {
            return
        }
        do {
            try await storeQueue.run { [applyCategoryPresets] in
                try await applyCategoryPresets([])
            }
        } catch {
            Self.logger.error("Category migration failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Factory

    private static func makeShared() -> AppContainer {
        do {
            return AppContainer(store: try OutfloStore.makeContainer(), defaults: .standard)
        } catch {
            logger.error("File store failed to open, using memory: \(error.localizedDescription, privacy: .public)")
        }
        do {
            return AppContainer(store: try OutfloStore.makeContainer(inMemory: true), defaults: .standard, storeFailed: true)
        } catch {
            // An in-memory store only fails when the schema itself is broken, which the package tests catch.
            fatalError("Outflo cannot open any store: \(error.localizedDescription)")
        }
    }
}

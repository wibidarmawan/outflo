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

    // MARK: - Properties

    /// True when the file store failed to open and data lives in memory only (shown in Settings).
    private(set) var storeFailed = false
    /// The clock used for new records and for notifications that arrive without a date.
    let now: @Sendable () -> Date
    /// Decides month and day boundaries for every screen.
    let calendar: Calendar

    let logTransactionFromNotification: LogTransactionFromNotification
    let getPendingTransactions: GetPendingTransactions
    let getPendingCount: GetPendingCount
    let confirmTransaction: ConfirmTransaction
    let confirmAllPendingTransactions: ConfirmAllPendingTransactions
    let updateTransaction: UpdateTransaction
    let deleteTransaction: DeleteTransaction
    let addManualTransaction: AddManualTransaction
    let getTransactions: GetTransactions
    let getCategories: GetCategories
    let addCategory: AddCategory
    let deleteCategory: DeleteCategory
    let countCategoryTransactions: CountCategoryTransactions
    let loadSettings: LoadSettings
    let saveSettings: SaveSettings
    let getIntakeStatus: GetIntakeStatus
    let getMonthlySummary: GetMonthlySummary

    // MARK: - Init

    /// Wires every use case to repositories on `store` and `defaults`.
    /// - Parameters:
    ///   - calendar: decides month and day boundaries (the device time zone by default).
    ///   - now: the clock; injected for tests.
    init(
        store: ModelContainer,
        defaults: UserDefaults,
        calendar: Calendar = .current,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        let transactions = SwiftDataTransactionRepository(modelContainer: store)
        let categories = SwiftDataCategoryRepository(modelContainer: store)
        let settings = UserDefaultsSettingsRepository(defaults: defaults)
        let intakeStatus = UserDefaultsIntakeStatusRepository(defaults: defaults)

        self.now = now
        self.calendar = calendar
        logTransactionFromNotification = LogTransactionFromNotification(
            transactions: transactions,
            categories: categories,
            intakeStatus: intakeStatus,
            parser: BCANotificationParser(),
            now: now
        )
        getPendingTransactions = GetPendingTransactions(transactions: transactions)
        getPendingCount = GetPendingCount(transactions: transactions)
        confirmTransaction = ConfirmTransaction(transactions: transactions)
        confirmAllPendingTransactions = ConfirmAllPendingTransactions(transactions: transactions)
        updateTransaction = UpdateTransaction(transactions: transactions)
        deleteTransaction = DeleteTransaction(transactions: transactions)
        addManualTransaction = AddManualTransaction(transactions: transactions, now: now)
        getTransactions = GetTransactions(transactions: transactions, calendar: calendar)
        getCategories = GetCategories(categories: categories)
        addCategory = AddCategory(categories: categories)
        deleteCategory = DeleteCategory(categories: categories, transactions: transactions)
        countCategoryTransactions = CountCategoryTransactions(transactions: transactions)
        loadSettings = LoadSettings(settings: settings)
        saveSettings = SaveSettings(settings: settings)
        getIntakeStatus = GetIntakeStatus(intakeStatus: intakeStatus)
        getMonthlySummary = GetMonthlySummary(transactions: transactions, categories: categories, calendar: calendar, now: now)
    }

    // MARK: - Factory

    private static func makeShared() -> AppContainer {
        do {
            return AppContainer(store: try OutfloStore.makeContainer(), defaults: .standard)
        } catch {
            logger.error("File store failed to open, using memory: \(error.localizedDescription, privacy: .public)")
        }
        do {
            let container = AppContainer(store: try OutfloStore.makeContainer(inMemory: true), defaults: .standard)
            container.storeFailed = true
            return container
        } catch {
            // An in-memory store only fails when the schema itself is broken, which the package tests catch.
            fatalError("Outflo cannot open any store: \(error.localizedDescription)")
        }
    }
}

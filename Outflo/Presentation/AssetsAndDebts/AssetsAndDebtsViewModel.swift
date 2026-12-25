//
//  AssetsAndDebtsViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for the Assets & Debts tab: every item of every type with the totals, and today's date for the due lines.
@Observable
@MainActor
final class AssetsAndDebtsViewModel {
    // MARK: - State

    /// Every type, each in the order to show.
    private(set) var content = AssetsOverview.empty
    /// False until every type has loaded once, so the empty cards do not flash.
    private(set) var hasLoaded = false
    /// The moment of the last load; due lines count from its day.
    private(set) var today: Date
    /// Decides day boundaries; the same calendar the use cases use.
    let calendar: Calendar

    @ObservationIgnored private let getDebts: GetDebts
    @ObservationIgnored private let getDebtPayments: GetDebtPayments
    @ObservationIgnored private let deleteDebt: DeleteDebt
    @ObservationIgnored private let getMoneyOwed: GetMoneyOwed
    @ObservationIgnored private let deleteMoneyOwed: DeleteMoneyOwed
    @ObservationIgnored private let getFixedAssets: GetFixedAssets
    @ObservationIgnored private let deleteFixedAsset: DeleteFixedAsset
    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let changes: StoreChangeSignal
    @ObservationIgnored private let now: () -> Date
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "AssetsAndDebtsViewModel")

    // MARK: - Init

    /// Creates the view model.
    /// - Parameters:
    ///   - changes: reloads the list after every store save.
    ///   - now: the clock; injected for tests.
    init(
        getDebts: GetDebts,
        getDebtPayments: GetDebtPayments,
        deleteDebt: DeleteDebt,
        getMoneyOwed: GetMoneyOwed,
        deleteMoneyOwed: DeleteMoneyOwed,
        getFixedAssets: GetFixedAssets,
        deleteFixedAsset: DeleteFixedAsset,
        settingsStore: AppSettingsStore,
        changes: StoreChangeSignal,
        calendar: Calendar,
        now: @escaping () -> Date
    ) {
        self.getDebts = getDebts
        self.getDebtPayments = getDebtPayments
        self.deleteDebt = deleteDebt
        self.getMoneyOwed = getMoneyOwed
        self.deleteMoneyOwed = deleteMoneyOwed
        self.getFixedAssets = getFixedAssets
        self.deleteFixedAsset = deleteFixedAsset
        self.settingsStore = settingsStore
        self.changes = changes
        self.calendar = calendar
        self.now = now
        today = now()
    }

    // MARK: - Derived

    /// True while the owner hides amounts on Summary, Assets & Debts and Wallets.
    var hidesAmounts: Bool {
        settingsStore.settings.hidesAmounts
    }

    // MARK: - Actions

    /// Loads every type and moves on to the current day; when one can't be read, everything stays as it is.
    func load() async {
        do {
            try await reload()
        } catch {
            Self.logger.error("Assets and debts failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Reloads and returns the debt `id` as it is stored now; nil when it is gone.
    func currentDebt(_ id: UUID) async -> Debt? {
        await load()
        return loadedDebt(id)
    }

    /// Reloads and returns the debt `id` with its payments, the last recorded first; nil when it is gone or either can't
    /// be read, so a form never claims an empty history.
    func currentDebtWithPayments(_ id: UUID) async -> (debt: Debt, payments: [DebtPayment])? {
        do {
            try await reload()
            guard let debt = loadedDebt(id) else {
                return nil
            }
            return (debt, try await getDebtPayments(debtID: id))
        } catch {
            Self.logger.error("Debt with payments failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Reloads and returns the money owed with `id` as it is stored now; nil when it is gone or can't be read, so a form
    /// never opens on an old amount.
    func currentMoneyOwed(_ id: UUID) async -> MoneyOwed? {
        do {
            try await reload()
        } catch {
            Self.logger.error("Money owed failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        return (content.moneyOwed.active + content.moneyOwed.settled).first { $0.id == id }
    }

    /// Reloads and returns the fixed asset with `id` as it is stored now; nil when it is gone or can't be read, so a form
    /// never opens on an old value.
    func currentFixedAsset(_ id: UUID) async -> FixedAsset? {
        do {
            try await reload()
        } catch {
            Self.logger.error("Fixed asset failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        return content.fixedAssets.assets.first { $0.id == id }
    }

    /// Deletes one item and reloads.
    func delete(_ item: AssetItem) async {
        do {
            switch item {
            case .debt(let debt): try await deleteDebt(id: debt.id)
            case .moneyOwed(let moneyOwed): try await deleteMoneyOwed(id: moneyOwed.id)
            case .fixedAsset(let fixedAsset): try await deleteFixedAsset(id: fixedAsset.id)
            }
        } catch {
            Self.logger.error("Delete failed: \(error.localizedDescription, privacy: .public)")
        }
        await load()
    }

    /// Hides or shows amounts on Summary, Assets & Debts and Wallets, and remembers the choice.
    func toggleAmountVisibility() {
        settingsStore.update { $0.hidesAmounts.toggle() }
    }

    /// Reloads after every store save until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in changes.changes() {
            await load()
        }
    }

    // MARK: - Helpers

    private func reload() async throws {
        content = AssetsOverview(
            debts: try await getDebts(),
            moneyOwed: try await getMoneyOwed(),
            fixedAssets: try await getFixedAssets()
        )
        today = now()
        hasLoaded = true
    }

    private func loadedDebt(_ id: UUID) -> Debt? {
        (content.debts.active + content.debts.paidOff).first { $0.id == id }
    }
}

//
//  SummaryViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for the Summary tab: the month shown, its numbers and the chart mode.
@Observable
@MainActor
final class SummaryViewModel {
    // MARK: - Types

    /// What the Summary screen shows in place of, or as, its chart.
    enum State: Equatable {
        case loading
        /// No myBCA notification has ever arrived and nothing is recorded: the setup card shows.
        case neverReceived
        /// Notifications arrive, but the month shown has neither income nor expenses.
        case emptyMonth
        case loaded(MonthlySummary)
    }

    // MARK: - State

    private(set) var state: State = .loading
    /// The first moment of the month shown.
    private(set) var month: Date
    /// Transactions waiting in the Review queue, across all months.
    private(set) var pendingCount = 0
    /// True when the data store failed to open and records are kept in memory only.
    let storeFailed: Bool

    /// Both kinds' summaries of the month shown, so switching kind needs no reload.
    @ObservationIgnored private var loadedSummaries: [CategoryKind: MonthlySummary] = [:]
    /// When the last notification arrived, as of the last load.
    @ObservationIgnored private var lastReceivedAt: Date?
    /// The current month at the last refresh, to notice when a new month begins.
    @ObservationIgnored private var lastCurrentMonth: Date
    @ObservationIgnored private let getMonthlySummary: GetMonthlySummary
    @ObservationIgnored private let getIntakeStatus: GetIntakeStatus
    @ObservationIgnored private let settingsStore: AppSettingsStore
    @ObservationIgnored private let changes: StoreChangeSignal
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "SummaryViewModel")

    // MARK: - Init

    /// Creates the view model on the current month.
    /// - Parameters:
    ///   - changes: reloads the summary after every store save.
    ///   - storeFailed: shows the in-memory store warning.
    ///   - calendar: decides where months start; the same calendar the use cases use.
    ///   - now: the clock; injected for tests.
    init(
        getMonthlySummary: GetMonthlySummary,
        getIntakeStatus: GetIntakeStatus,
        settingsStore: AppSettingsStore,
        changes: StoreChangeSignal,
        storeFailed: Bool = false,
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.getMonthlySummary = getMonthlySummary
        self.getIntakeStatus = getIntakeStatus
        self.settingsStore = settingsStore
        self.changes = changes
        self.storeFailed = storeFailed
        self.calendar = calendar
        self.now = now
        let currentMonth = Self.monthStart(of: now(), in: calendar)
        month = currentMonth
        lastCurrentMonth = currentMonth
    }

    // MARK: - Derived

    /// Whether the chart and category list show expenses or income; the owner's last pick.
    var summaryKind: CategoryKind {
        settingsStore.settings.summaryKind
    }

    /// The chart the owner picked last.
    var chartMode: SummaryChartMode {
        settingsStore.settings.summaryChartMode
    }

    /// False on the current month: the future has no spending to show.
    var canGoToNextMonth: Bool {
        month < Self.monthStart(of: now(), in: calendar)
    }

    // MARK: - Actions

    /// Loads both kinds' summaries of the month shown and shows the chosen kind.
    func load() async {
        let requestedMonth = month
        do {
            let expenses = try await getMonthlySummary(monthContaining: requestedMonth, kind: .expense)
            let income = try await getMonthlySummary(monthContaining: requestedMonth, kind: .income)
            let status = try await getIntakeStatus()
            guard requestedMonth == month else {
                return
            }
            loadedSummaries = [.expense: expenses, .income: income]
            lastReceivedAt = status.lastReceivedAt
            pendingCount = expenses.pendingCount
            showLoadedSummary()
        } catch {
            Self.logger.error("Summary failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Loads the month shown, first moving to a new current month when the old current month was on screen.
    func refresh() async {
        followCurrentMonth()
        await load()
    }

    /// Steps back one month and loads it.
    func previousMonth() async {
        guard let previous = calendar.date(byAdding: .month, value: -1, to: month) else {
            return
        }
        month = previous
        await load()
    }

    /// Steps forward one month and loads it; does nothing on the current month.
    func nextMonth() async {
        guard canGoToNextMonth, let next = calendar.date(byAdding: .month, value: 1, to: month) else {
            return
        }
        month = next
        await load()
    }

    /// Switches between expenses and income at once, from the summaries already loaded, and remembers the choice.
    func setSummaryKind(_ kind: CategoryKind) {
        settingsStore.update { $0.summaryKind = kind }
        showLoadedSummary()
    }

    /// Switches the chart and remembers the choice.
    func setChartMode(_ mode: SummaryChartMode) {
        settingsStore.update { $0.summaryChartMode = mode }
    }

    /// Reloads after every store save until the calling task is cancelled.
    func observeStoreChanges() async {
        for await _ in changes.changes() {
            await refresh()
        }
    }

    // MARK: - Helpers

    /// Shows the chosen kind's loaded summary; before the first load there is none and the state stays as it is.
    private func showLoadedSummary() {
        guard let summary = loadedSummaries[summaryKind] else {
            return
        }
        state = Self.state(for: summary, lastReceivedAt: lastReceivedAt)
    }

    /// A new month began while the app stayed open: a screen on the old current month moves on; a browsed month stays.
    private func followCurrentMonth() {
        let currentMonth = Self.monthStart(of: now(), in: calendar)
        defer { lastCurrentMonth = currentMonth }
        guard currentMonth != lastCurrentMonth, month == lastCurrentMonth else {
            return
        }
        month = currentMonth
    }

    private static func state(for summary: MonthlySummary, lastReceivedAt: Date?) -> State {
        guard summary.incomeTotal == 0, summary.expenseTotal == 0 else {
            return .loaded(summary)
        }
        return lastReceivedAt == nil ? .neverReceived : .emptyMonth
    }

    private static func monthStart(of date: Date, in calendar: Calendar) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date
    }
}

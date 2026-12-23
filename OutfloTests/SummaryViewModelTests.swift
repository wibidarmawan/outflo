//
//  SummaryViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import SwiftData
import Testing
@testable import Outflo

@MainActor
@Suite struct SummaryViewModelTests {
    // MARK: - Constants

    private static let reloadAttempts = 50
    private static let reloadPollInterval = Duration.milliseconds(20)

    // MARK: - Fixtures

    private let calendar: Calendar
    private let now: Date
    private let container: AppContainer
    private let changeCenter = NotificationCenter()

    init() throws {
        var jakarta = Calendar(identifier: .gregorian)
        jakarta.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        calendar = jakarta
        let fixedNow = try #require(jakarta.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 12)))
        now = fixedNow
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(
            store: try OutfloStore.makeContainer(inMemory: true),
            defaults: defaults,
            calendar: jakarta,
            now: { fixedNow }
        )
    }

    private func makeViewModel() -> SummaryViewModel {
        makeViewModel(clock: TestClock(now))
    }

    private func makeViewModel(clock: TestClock) -> SummaryViewModel {
        SummaryViewModel(
            getMonthlySummary: container.getMonthlySummary,
            settingsStore: container.makeSettingsStore(),
            changes: StoreChangeSignal(center: changeCenter),
            calendar: calendar,
            now: { clock.now }
        )
    }

    private func logSpending(_ body: String, on date: Date) async throws {
        let notification = IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date)
        _ = try await container.logTransactionFromNotification(notification)
    }

    private func monthStart(of date: Date) throws -> Date {
        try #require(calendar.dateInterval(of: .month, for: date)).start
    }

    // MARK: - Tests

    @Test func emptyMonthWhenNothingWasEverRecorded() async throws {
        let viewModel = makeViewModel()

        await viewModel.load()

        #expect(try viewModel.state == .emptyMonth(monthStart(of: now)))
    }

    @Test func emptyMonthWhenReceivedButNoSpending() async throws {
        let lastMonth = try #require(calendar.date(byAdding: .month, value: -1, to: now))
        try await logSpending("You spent IDR 50,000.00 at Transportation.", on: lastMonth)
        let viewModel = makeViewModel()

        await viewModel.load()

        #expect(try viewModel.state == .emptyMonth(monthStart(of: now)))
    }

    @Test func loadedWithSummary() async throws {
        try await logSpending("You spent IDR 7,500.00 at Groceries.", on: now)
        let viewModel = makeViewModel()

        await viewModel.load()

        guard case .loaded(let summary) = viewModel.state else {
            Issue.record("Expected a loaded summary, got \(viewModel.state)")
            return
        }
        #expect(summary.total == 7_500)
        #expect(viewModel.pendingCount == 1)
    }

    @Test func chartModePersists() {
        let viewModel = makeViewModel()

        viewModel.setChartMode(.daily)

        #expect(viewModel.chartMode == .daily)
        #expect(container.makeSettingsStore().settings.summaryChartMode == .daily)
    }

    @Test func summaryKindDefaultsToExpenseAndPersists() async throws {
        try await logSpending("You received IDR 11,000,000.00 from SENDER.", on: now)
        let viewModel = makeViewModel()
        #expect(viewModel.summaryKind == .expense)
        await viewModel.load()

        viewModel.setSummaryKind(.income)

        #expect(viewModel.summaryKind == .income)
        #expect(container.makeSettingsStore().settings.summaryKind == .income)
        guard case .loaded(let summary) = viewModel.state else {
            Issue.record("Expected a loaded summary, got \(viewModel.state)")
            return
        }
        #expect(summary.kind == .income)
        #expect(summary.total == 11_000_000)
    }

    @Test func incomeOnlyMonthIsLoadedWithEmptyExpenseChart() async throws {
        try await logSpending("You received IDR 11,000,000.00 from SENDER.", on: now)
        let viewModel = makeViewModel()

        await viewModel.load()

        guard case .loaded(let summary) = viewModel.state else {
            Issue.record("Expected a loaded summary, got \(viewModel.state)")
            return
        }
        #expect(summary.kind == .expense)
        #expect(summary.total == 0)
        #expect(summary.categories.isEmpty)
        #expect(summary.incomeTotal == 11_000_000)
    }

    @Test func netIsIncomeMinusExpenses() async throws {
        try await logSpending("You received IDR 11,000,000.00 from SENDER.", on: now)
        try await logSpending("You spent IDR 7,500.00 at Groceries.", on: now)
        let viewModel = makeViewModel()

        await viewModel.load()

        guard case .loaded(let summary) = viewModel.state else {
            Issue.record("Expected a loaded summary, got \(viewModel.state)")
            return
        }
        #expect(summary.incomeTotal == 11_000_000)
        #expect(summary.expenseTotal == 7_500)
        #expect(summary.net == 10_992_500)
    }

    @Test func cannotGoPastCurrentMonth() async throws {
        let viewModel = makeViewModel()
        let currentMonth = try monthStart(of: now)
        let previousMonth = try #require(calendar.date(byAdding: .month, value: -1, to: currentMonth))

        await viewModel.nextMonth()
        #expect(viewModel.month == currentMonth)
        #expect(!viewModel.canGoToNextMonth)

        await viewModel.previousMonth()
        #expect(viewModel.month == previousMonth)
        #expect(viewModel.canGoToNextMonth)

        await viewModel.nextMonth()
        #expect(viewModel.month == currentMonth)
    }

    @Test func followsCurrentMonthWhenANewMonthBegins() async throws {
        let clock = TestClock(now)
        let viewModel = makeViewModel(clock: clock)
        let nextMonthDay = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 2, hour: 9)))

        let nextMonth = try monthStart(of: nextMonthDay)

        clock.set(nextMonthDay)
        await viewModel.refresh()

        #expect(viewModel.month == nextMonth)
        #expect(!viewModel.canGoToNextMonth)
    }

    @Test func keepsBrowsedMonthWhenANewMonthBegins() async throws {
        let clock = TestClock(now)
        let viewModel = makeViewModel(clock: clock)
        await viewModel.previousMonth()
        let browsedMonth = viewModel.month
        let nextMonthDay = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 2, hour: 9)))

        clock.set(nextMonthDay)
        await viewModel.refresh()

        #expect(viewModel.month == browsedMonth)
    }

    @Test func reloadsOnStoreChange() async throws {
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(try viewModel.state == .emptyMonth(monthStart(of: now)))
        let observer = Task { await viewModel.observeStoreChanges() }
        defer { observer.cancel() }

        try await logSpending("You spent IDR 31,000.00 at Food & Beverage.", on: now)
        for _ in 0..<Self.reloadAttempts {
            changeCenter.post(name: ModelContext.didSave, object: nil)
            try await Task.sleep(for: Self.reloadPollInterval)
            if case .loaded = viewModel.state {
                break
            }
        }

        guard case .loaded(let summary) = viewModel.state else {
            Issue.record("Expected a reload after the store changed, got \(viewModel.state)")
            return
        }
        #expect(summary.total == 31_000)
    }
}

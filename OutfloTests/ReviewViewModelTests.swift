//
//  ReviewViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct ReviewViewModelTests {
    // MARK: - Fixtures

    private let calendar: Calendar
    private let now: Date
    private let container: AppContainer
    private let badgeCounts = BadgeRecorder()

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

    private func makeViewModel() -> ReviewViewModel {
        let recorder = badgeCounts
        return ReviewViewModel(
            getPendingTransactions: container.getPendingTransactions,
            confirmTransaction: container.confirmTransaction,
            confirmAllPendingTransactions: container.confirmAllPendingTransactions,
            deleteTransaction: container.deleteTransaction,
            getCategories: container.getCategories,
            getWallets: container.getWallets,
            updateBadge: { count in recorder.counts.append(count) },
            getPendingCount: container.getPendingCount,
            changes: StoreChangeSignal(center: NotificationCenter())
        )
    }

    private func logNotification(_ body: String, hoursAgo: Int) async throws {
        let date = try #require(calendar.date(byAdding: .hour, value: -hoursAgo, to: now))
        let notification = IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date)
        _ = try await container.logTransactionFromNotification(notification)
    }

    // MARK: - Tests

    @Test func loadsPendingInOrder() async throws {
        try await logNotification("You spent IDR 50,000.00 at Transportation.", hoursAgo: 3)
        try await logNotification("You paid IDR 500,000.00 to someone.", hoursAgo: 5)
        try await logNotification("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 1)
        let viewModel = makeViewModel()

        await viewModel.load()

        #expect(viewModel.rows.map(\.amount) == [nil, 31_000, 50_000])
        #expect(viewModel.category(for: viewModel.rows[1])?.name == "Food & Beverage")
        #expect(viewModel.hasLoaded)
    }

    @Test func confirmRemovesRowAndRefreshesBadge() async throws {
        try await logNotification("You spent IDR 50,000.00 at Transportation.", hoursAgo: 3)
        try await logNotification("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 1)
        let viewModel = makeViewModel()
        await viewModel.load()
        let first = try #require(viewModel.rows.first)

        await viewModel.confirm(first.id)

        #expect(viewModel.rows.map(\.amount) == [50_000])
        #expect(badgeCounts.counts.last == 1)
    }

    @Test func confirmAllLeavesUnrecognized() async throws {
        try await logNotification("You spent IDR 50,000.00 at Transportation.", hoursAgo: 3)
        try await logNotification("You paid IDR 500,000.00 to someone.", hoursAgo: 5)
        try await logNotification("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 1)
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.confirmableCount == 2)

        await viewModel.confirmAll()

        #expect(viewModel.rows.count == 1)
        #expect(viewModel.rows.first?.parseResult == .unrecognized)
        #expect(viewModel.confirmableCount == 0)
        #expect(badgeCounts.counts.last == 1)
    }

    @Test func deleteRemovesRow() async throws {
        try await logNotification("You spent IDR 50,000.00 at Transportation.", hoursAgo: 3)
        let viewModel = makeViewModel()
        await viewModel.load()
        let row = try #require(viewModel.rows.first)

        await viewModel.delete(row.id)

        #expect(viewModel.rows.isEmpty)
        #expect(try await container.getPendingCount() == 0)
        #expect(badgeCounts.counts.last == 0)
    }

    @Test func unrecognizedCannotBeQuickConfirmed() async throws {
        try await logNotification("You paid IDR 500,000.00 to someone.", hoursAgo: 5)
        let viewModel = makeViewModel()
        await viewModel.load()
        let row = try #require(viewModel.rows.first)

        #expect(!viewModel.canQuickConfirm(row))
        await viewModel.confirm(row.id)

        #expect(viewModel.rows.count == 1)
    }

    @Test func reviewCannotQuickConfirmUnknownKind() async throws {
        try await logNotification("You paid IDR 500,000.00 to someone.", hoursAgo: 5)
        var unknownKind = try #require(try await container.getPendingTransactions().first)
        unknownKind.amount = 500_000
        try await container.updateTransaction(unknownKind)
        let viewModel = makeViewModel()
        await viewModel.load()
        let row = try #require(viewModel.rows.first)
        #expect(row.amount == 500_000)
        #expect(row.kind == nil)

        #expect(!viewModel.canQuickConfirm(row))
        #expect(viewModel.confirmableCount == 0)
        await viewModel.confirm(row.id)

        #expect(viewModel.rows.map(\.id) == [row.id])
    }

    @Test func reviewExposesWalletNames() async throws {
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        try await logNotification("You spent IDR 50,000.00 at Transportation.", hoursAgo: 3)
        let viewModel = makeViewModel()

        await viewModel.load()

        #expect(viewModel.rows.first?.walletID == bca.id)
        #expect(viewModel.walletsByID[bca.id]?.name == "BCA")
        #expect(viewModel.canEdit(try #require(viewModel.rows.first)))
    }
}

/// Collects the badge numbers the view model sets.
@MainActor
private final class BadgeRecorder {
    var counts: [Int] = []
}

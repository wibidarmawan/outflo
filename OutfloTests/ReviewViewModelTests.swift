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

    /// The key of the GoPay wallet preset.
    private static let goPayPresetKey = "gopay"

    private func goPayPreset() throws -> WalletPreset {
        try #require(WalletPresets.preset(key: Self.goPayPresetKey))
    }

    private func makeViewModel() -> ReviewViewModel {
        let recorder = badgeCounts
        return ReviewViewModel(
            getPendingTransactions: container.getPendingTransactions,
            confirmTransaction: container.confirmTransaction,
            confirmAllPendingTransactions: container.confirmAllPendingTransactions,
            deleteTransaction: container.deleteTransaction,
            findTransferMatches: container.findTransferMatches,
            mergeTransferMatch: container.mergeTransferMatch,
            dismissTransferMatch: container.dismissTransferMatch,
            deletePendingPromos: container.deletePendingPromos,
            getCategories: container.getCategories,
            getWallets: container.getWallets,
            getMoneyOwed: container.getMoneyOwed,
            updateBadge: { count in recorder.counts.append(count) },
            getReviewCounts: container.getReviewCounts,
            changes: StoreChangeSignal(center: NotificationCenter())
        )
    }

    private func logNotification(_ body: String, hoursAgo: Int) async throws {
        let date = try #require(calendar.date(byAdding: .hour, value: -hoursAgo, to: now))
        let notification = IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date)
        _ = try await container.logTransactionFromNotification(notification)
    }

    private func logNotification(title: String, body: String, appName: String?, date: Date) async throws {
        let notification = IncomingNotification(title: title, body: body, date: date, appName: appName)
        _ = try await container.logTransactionFromNotification(notification)
    }

    /// Lends 500,000 to Budi from a new BCA wallet and records all of it back; returns the loan.
    private func addRepaidLoan() async throws -> (walletID: UUID, loan: Domain.Transaction) {
        let wallet = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 1_000_000)
        let loan = try await container.saveMoneyOwedTransfer(
            id: nil, amount: 500_000, date: now, note: nil,
            party: .new(name: "Budi"), direction: .lent(fromWalletID: wallet.id)
        )
        let personID = try #require(loan.moneyOwedID)
        _ = try await container.saveMoneyOwedTransfer(
            id: nil, amount: 500_000, date: now, note: nil,
            party: .existing(id: personID), direction: .returned(toWalletID: wallet.id)
        )
        return (wallet.id, loan)
    }

    // MARK: - Tests

    @Test func loadsPendingInOrder() async throws {
        try await logNotification("You spent IDR 50,000.00 at Transportation.", hoursAgo: 3)
        try await logNotification("Your card was used.", hoursAgo: 5)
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
        try await logNotification("Your card was used.", hoursAgo: 5)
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
        #expect(try await container.getReviewCounts().waiting == 0)
        #expect(badgeCounts.counts.last == 0)
    }

    @Test func unrecognizedCannotBeQuickConfirmed() async throws {
        try await logNotification("Your card was used.", hoursAgo: 5)
        let viewModel = makeViewModel()
        await viewModel.load()
        let row = try #require(viewModel.rows.first)

        #expect(!viewModel.canQuickConfirm(row))
        await viewModel.confirm(row.id)

        #expect(viewModel.rows.count == 1)
    }

    @Test func reviewCannotQuickConfirmUnknownKind() async throws {
        try await logNotification("Your card was used.", hoursAgo: 5)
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

    @Test func matchedRowsMoveIntoACard() async throws {
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 200_000)
        let goPay = try await container.addWallet(preset: try goPayPreset(), name: "", balance: 0)
        let outgoingDate = try #require(calendar.date(byAdding: .minute, value: -10, to: now))
        let incomingDate = try #require(calendar.date(byAdding: .minute, value: -8, to: now))
        try await logNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 101,000.00 at Account Transfer.",
            appName: "myBCA",
            date: outgoingDate
        )
        try await logNotification(
            title: "GoPay",
            body: "Dana masuk Rp100.000 dari BCA",
            appName: "GoPay",
            date: incomingDate
        )
        let viewModel = makeViewModel()

        await viewModel.load()

        #expect(viewModel.matches.count == 1)
        #expect(viewModel.matches.first?.outgoing.walletID == bca.id)
        #expect(viewModel.matches.first?.incoming.walletID == goPay.id)
        #expect(viewModel.matches.first?.fee == 1_000)
        #expect(viewModel.rows.isEmpty)
        #expect(!viewModel.isEmpty)
    }

    @Test func mergeLeavesOneConfirmedTransfer() async throws {
        _ = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 200_000)
        _ = try await container.addWallet(preset: try goPayPreset(), name: "", balance: 0)
        let outgoingDate = try #require(calendar.date(byAdding: .minute, value: -10, to: now))
        let incomingDate = try #require(calendar.date(byAdding: .minute, value: -8, to: now))
        try await logNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 101,000.00 at Account Transfer.",
            appName: "myBCA",
            date: outgoingDate
        )
        try await logNotification(
            title: "GoPay",
            body: "Dana masuk Rp100.000 dari BCA",
            appName: "GoPay",
            date: incomingDate
        )
        let viewModel = makeViewModel()
        await viewModel.load()
        let match = try #require(viewModel.matches.first)

        await viewModel.merge(match)

        #expect(viewModel.matches.isEmpty)
        #expect(viewModel.rows.isEmpty)
        #expect(viewModel.isEmpty)
        #expect(try await container.getReviewCounts().waiting == 0)
        #expect(badgeCounts.counts.last == 0)
    }

    @Test func dismissKeepsBothRows() async throws {
        _ = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 200_000)
        _ = try await container.addWallet(preset: try goPayPreset(), name: "", balance: 0)
        let outgoingDate = try #require(calendar.date(byAdding: .minute, value: -10, to: now))
        let incomingDate = try #require(calendar.date(byAdding: .minute, value: -8, to: now))
        try await logNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 101,000.00 at Account Transfer.",
            appName: "myBCA",
            date: outgoingDate
        )
        try await logNotification(
            title: "GoPay",
            body: "Dana masuk Rp100.000 dari BCA",
            appName: "GoPay",
            date: incomingDate
        )
        let viewModel = makeViewModel()
        await viewModel.load()
        let match = try #require(viewModel.matches.first)

        await viewModel.dismiss(match)

        #expect(viewModel.matches.isEmpty)
        #expect(viewModel.rows.count == 2)
        #expect(badgeCounts.counts.last == 2)
    }

    @Test func promosAreGroupedAndDeleted() async throws {
        try await logNotification("You spent IDR 31,000.00 at Food & Beverage.", hoursAgo: 1)
        try await logNotification(
            title: "GoPay",
            body: "Dapatkan cashback hingga Rp50.000!",
            appName: "GoPay",
            date: now
        )
        let viewModel = makeViewModel()

        await viewModel.load()

        #expect(viewModel.rows.count == 1)
        #expect(viewModel.promoRows.count == 1)
        #expect(viewModel.promoRows.first?.possiblePromo == true)

        await viewModel.deleteAllPromos()

        #expect(viewModel.promoRows.isEmpty)
        #expect(viewModel.rows.count == 1)
        #expect(viewModel.rows.first?.amount == 31_000)
        #expect(badgeCounts.counts.last == 1)
    }

    @Test func ownTransferMarkSkipsMatchedRows() async throws {
        _ = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 500_000)
        _ = try await container.addWallet(preset: try goPayPreset(), name: "", balance: 0)
        let matchedOutgoingDate = try #require(calendar.date(byAdding: .minute, value: -10, to: now))
        let matchedIncomingDate = try #require(calendar.date(byAdding: .minute, value: -8, to: now))
        let unmatchedOutgoingDate = try #require(calendar.date(byAdding: .hour, value: -2, to: now))
        try await logNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 100,000.00 at Account Transfer.",
            appName: "myBCA",
            date: matchedOutgoingDate
        )
        try await logNotification(
            title: "GoPay",
            body: "Dana masuk Rp100.000 dari BCA",
            appName: "GoPay",
            date: matchedIncomingDate
        )
        try await logNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 50,000.00 at Account Transfer.",
            appName: "myBCA",
            date: unmatchedOutgoingDate
        )
        let viewModel = makeViewModel()

        await viewModel.load()

        let matchedOutgoing = try #require(viewModel.matches.first?.outgoing)
        let unmatchedOutgoing = try #require(viewModel.rows.first)
        #expect(!viewModel.showsOwnTransferMark(matchedOutgoing))
        #expect(viewModel.showsOwnTransferMark(unmatchedOutgoing))
    }

    @Test func refusedDeleteRaisesTheAlert() async throws {
        let (_, loan) = try await addRepaidLoan()
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.moneyOwedNames[try #require(loan.moneyOwedID)] == "Budi")
        #expect(!viewModel.isShowingDeleteRefusal)

        await viewModel.delete(loan.id)

        #expect(viewModel.isShowingDeleteRefusal)
        #expect(try await container.getTransactions(monthContaining: now).count == 2)
    }
}

/// Collects the badge numbers the view model sets.
@MainActor
private final class BadgeRecorder {
    var counts: [Int] = []
}

//
//  WalletDetailViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct WalletDetailViewModelTests {
    // MARK: - Fixtures

    private let calendar: Calendar
    private let now: Date
    private let container: AppContainer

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

    private func makeViewModel(walletID: UUID) -> WalletDetailViewModel {
        WalletDetailViewModel(
            walletID: walletID,
            language: .english,
            getWalletBalances: container.getWalletBalances,
            getWalletTransactions: container.getWalletTransactions,
            getCategories: container.getCategories,
            getWallets: container.getWallets,
            getMoneyOwed: container.getMoneyOwed,
            adjustWalletBalance: container.adjustWalletBalance,
            renameWallet: container.renameWallet,
            updateWalletSourceApps: container.updateWalletSourceApps,
            deleteWallet: container.deleteWallet,
            settingsStore: container.makeSettingsStore(),
            changes: StoreChangeSignal(center: NotificationCenter()),
            calendar: calendar
        )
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

    @Test func detailAdjustCreatesAdjustmentAndUpdatesBalance() async throws {
        let wallet = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        let viewModel = makeViewModel(walletID: wallet.id)
        await viewModel.load()
        #expect(viewModel.balance?.balance == 100_000)

        viewModel.adjustText = "80,000"
        try await viewModel.adjust()

        #expect(viewModel.balance?.balance == 80_000)
        let rows = viewModel.sections.flatMap(\.rows)
        #expect(rows.map(\.transaction.kind) == [.adjustment])
        #expect(rows.first?.transaction.amount == -20_000)
        #expect(viewModel.sections.first?.day == calendar.startOfDay(for: now))
    }

    @Test func detailCannotDeleteWithHistory() async throws {
        let used = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        let unused = try await container.addWallet(preset: nil, name: "Arisan", balance: 0)
        _ = try await container.adjustWalletBalance(walletID: used.id, actualBalance: 90_000)
        let usedViewModel = makeViewModel(walletID: used.id)
        let unusedViewModel = makeViewModel(walletID: unused.id)

        await usedViewModel.load()
        await unusedViewModel.load()

        #expect(!usedViewModel.canDelete)
        #expect(unusedViewModel.canDelete)
        try await unusedViewModel.delete()
        #expect(try await container.getWallets().map(\.id) == [used.id])
    }

    @Test func detailMarksIncomeFromBeforeTheOpeningBalance() async throws {
        let wallet = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 1_000_000)
        let older = Transaction(
            amount: 10_941_000,
            date: now.addingTimeInterval(-60),
            status: .confirmed,
            source: .manual,
            parseResult: .ok,
            createdAt: now,
            kind: .income,
            walletID: wallet.id
        )
        let newer = Transaction(
            amount: 350_000,
            date: now,
            status: .confirmed,
            source: .manual,
            parseResult: .ok,
            createdAt: now,
            kind: .income,
            walletID: wallet.id
        )
        let viewModel = makeViewModel(walletID: wallet.id)

        await viewModel.load()

        #expect(viewModel.isBeforeOpeningBalance(older))
        #expect(!viewModel.isBeforeOpeningBalance(newer))
    }

    @Test func detailShowsTransfersIntoWallet() async throws {
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        let gopay = try #require(WalletPresets.preset(key: "gopay"))
        let ewallet = try await container.addWallet(preset: gopay, name: "", balance: 0)
        _ = try await container.addTransfer(fromWalletID: bca.id, toWalletID: ewallet.id, amount: 30_000, note: nil, date: now)
        let viewModel = makeViewModel(walletID: ewallet.id)

        await viewModel.load()

        #expect(viewModel.balance?.balance == 30_000)
        let rows = viewModel.sections.flatMap(\.rows)
        #expect(rows.map(\.transaction.kind) == [.transfer])
        #expect(rows.first?.transaction.destinationWalletID == ewallet.id)
        #expect(viewModel.walletsByID[bca.id]?.name == "BCA")
    }

    @Test func detailRenameUpdatesBalanceWallet() async throws {
        let wallet = try await container.addWallet(preset: nil, name: "Arisan", balance: 0)
        let viewModel = makeViewModel(walletID: wallet.id)
        await viewModel.load()

        try await viewModel.rename(to: "Arisan Kantor")

        #expect(viewModel.balance?.wallet.name == "Arisan Kantor")
    }

    @Test func updatesSourceApps() async throws {
        let wallet = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 0)
        let viewModel = makeViewModel(walletID: wallet.id)
        await viewModel.load()

        try await viewModel.updateSourceApps(["  myBCA ", "BCA mobile", "mybca", "   "])

        #expect(viewModel.balance?.wallet.sourceAppNames == ["myBCA", "BCA mobile"])
        let stored = try await container.getWallets().first { $0.id == wallet.id }
        #expect(stored?.sourceAppNames == ["myBCA", "BCA mobile"])
    }

    @Test func sourceAppInUseKeepsOldList() async throws {
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 0)
        let gopayPreset = try #require(WalletPresets.preset(key: "gopay"))
        let gopay = try await container.addWallet(preset: gopayPreset, name: "", balance: 0)
        _ = try await container.updateWalletSourceApps(walletID: bca.id, appNames: ["myBCA"])
        _ = try await container.updateWalletSourceApps(walletID: gopay.id, appNames: ["GoPay"])

        let viewModel = makeViewModel(walletID: gopay.id)
        await viewModel.load()
        #expect(viewModel.balance?.wallet.sourceAppNames == ["GoPay"])

        await #expect(throws: DomainError.sourceAppInUse) {
            try await viewModel.updateSourceApps(["GoPay", "myBCA"])
        }

        #expect(viewModel.balance?.wallet.sourceAppNames == ["GoPay"])
    }

    @Test func detailKnowsWhoALinkedTransferIsWith() async throws {
        let (walletID, loan) = try await addRepaidLoan()
        let viewModel = makeViewModel(walletID: walletID)

        await viewModel.load()

        #expect(viewModel.moneyOwedNames[try #require(loan.moneyOwedID)] == "Budi")
    }
}

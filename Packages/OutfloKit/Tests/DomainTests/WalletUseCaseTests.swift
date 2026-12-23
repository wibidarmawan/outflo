//
//  WalletUseCaseTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct WalletUseCaseTests {
    private typealias Fixtures = TransactionFixtures
    private let startDate = TransactionFixtures.referenceDate
    private let oneHour: TimeInterval = 3_600

    private func makeWallet(
        name: String = "BCA",
        type: WalletType = .bank,
        openingBalance: Decimal = 0,
        sourceAppNames: [String] = []
    ) -> Wallet {
        Wallet(
            name: name,
            type: type,
            colorKey: .blue,
            symbolName: "building.columns.fill",
            openingBalance: openingBalance,
            balanceStartDate: startDate,
            sourceAppNames: sourceAppNames
        )
    }

    private func clock(_ date: Date) -> @Sendable () -> Date {
        { date }
    }

    // MARK: - Add and rename

    @Test func addWalletFromPresetAndCustom() async throws {
        let wallets = FakeWalletRepository()
        let addWallet = AddWallet(wallets: wallets, now: clock(startDate))

        let bca = try await addWallet(preset: WalletPresets.bca, name: "", balance: 100_000)
        #expect(bca.name == "BCA")
        #expect(bca.type == .bank)
        #expect(bca.presetKey == "bca")
        #expect(bca.sourceAppNames == ["myBCA"])
        #expect(bca.balanceStartDate == startDate)
        #expect(bca.openingBalance == 100_000)

        let arisan = try await addWallet(preset: nil, name: "  Arisan ", balance: 0)
        #expect(arisan.name == "Arisan")
        #expect(arisan.type == .other)
        #expect(arisan.presetKey == nil)
        #expect(arisan.sourceAppNames.isEmpty)
        #expect(arisan.colorKey == WalletPresets.otherStyle.colorKey)
        #expect(arisan.symbolName == WalletPresets.otherStyle.symbolName)

        await #expect(throws: DomainError.duplicateWalletName) {
            try await addWallet(preset: nil, name: "bca", balance: 0)
        }

        let business = try await addWallet(preset: WalletPresets.bca, name: "BCA Bisnis", balance: 0)
        #expect(business.name == "BCA Bisnis")
        #expect(business.sourceAppNames.isEmpty)
        #expect(await wallets.all().count == 3)
    }

    @Test func addWalletStoresCashPresetKey() async throws {
        let cashPreset = try #require(WalletPresets.preset(key: "cash"))
        let cash = try await AddWallet(wallets: FakeWalletRepository(), now: clock(startDate))(
            preset: cashPreset, name: "", balance: 50_000
        )
        #expect(cash.presetKey == "cash")
        #expect(cash.type == .cash)
    }

    @Test func addWalletRejectsNegativeBalanceAndEmptyName() async throws {
        let wallets = FakeWalletRepository()
        let addWallet = AddWallet(wallets: wallets, now: clock(startDate))

        await #expect(throws: DomainError.invalidAmount) {
            try await addWallet(preset: nil, name: "Arisan", balance: -1)
        }
        await #expect(throws: DomainError.invalidAmount) {
            try await addWallet(preset: nil, name: "   ", balance: 0)
        }
        #expect(await wallets.all().isEmpty)
    }

    @Test func renameWalletFollowsNameRules() async throws {
        let bca = makeWallet(name: "BCA")
        let gopay = makeWallet(name: "GoPay", type: .ewallet)
        let wallets = FakeWalletRepository([bca, gopay])
        let renameWallet = RenameWallet(wallets: wallets)

        try await renameWallet(id: bca.id, name: " BCA Utama ")
        #expect(await wallets.wallet(id: bca.id)?.name == "BCA Utama")

        try await renameWallet(id: gopay.id, name: "gopay")
        #expect(await wallets.wallet(id: gopay.id)?.name == "gopay")

        await #expect(throws: DomainError.duplicateWalletName) {
            try await renameWallet(id: gopay.id, name: "bca utama")
        }
        await #expect(throws: DomainError.invalidAmount) {
            try await renameWallet(id: gopay.id, name: " ")
        }
        await #expect(throws: DomainError.notFound) {
            try await renameWallet(id: UUID(), name: "Jago")
        }
    }

    // MARK: - Balances

    @Test func balanceCountsFromStartDateInclusive() async throws {
        let source = makeWallet(name: "BCA", openingBalance: 100_000)
        let destination = makeWallet(name: "GoPay", type: .ewallet)
        let rows = [
            Fixtures.make(amount: 10_000, date: startDate, status: .confirmed, kind: .expense, walletID: source.id),
            Fixtures.make(amount: 5_000, date: startDate.addingTimeInterval(-1), status: .confirmed, kind: .expense, walletID: source.id),
            Fixtures.make(amount: 20_000, date: startDate.addingTimeInterval(oneHour), status: .pending, kind: .income, walletID: source.id),
            Fixtures.make(amount: nil, date: startDate.addingTimeInterval(oneHour), status: .pending, parseResult: .unrecognized, kind: nil, walletID: source.id),
            Fixtures.make(
                amount: 30_000,
                date: startDate.addingTimeInterval(2 * oneHour),
                status: .confirmed,
                kind: .transfer,
                walletID: source.id,
                destinationWalletID: destination.id
            )
        ]
        let getBalances = GetWalletBalances(wallets: FakeWalletRepository([destination, source]), transactions: FakeTransactionRepository(rows))

        let balances = try await getBalances()

        #expect(balances.map(\.wallet.id) == [source.id, destination.id])
        #expect(balances.first { $0.wallet.id == source.id }?.balance == 80_000)
        #expect(balances.first { $0.wallet.id == destination.id }?.balance == 30_000)
    }

    @Test func onlyDatesBeforeTheStartAreBeforeTheOpeningBalance() {
        let wallet = makeWallet(openingBalance: 100_000)
        #expect(wallet.isBeforeOpeningBalance(startDate.addingTimeInterval(-1)))
        #expect(!wallet.isBeforeOpeningBalance(startDate))
        #expect(!wallet.isBeforeOpeningBalance(startDate.addingTimeInterval(1)))
    }

    @Test func getWalletsOrdersByTypeThenName() async throws {
        let wallets = FakeWalletRepository([
            makeWallet(name: "Arisan", type: .other),
            makeWallet(name: "Tunai", type: .cash),
            makeWallet(name: "OVO", type: .ewallet),
            makeWallet(name: "Jago", type: .bank),
            makeWallet(name: "BCA", type: .bank),
            makeWallet(name: "DANA", type: .ewallet)
        ])

        let names = try await GetWallets(wallets: wallets)().map(\.name)

        #expect(names == ["BCA", "Jago", "DANA", "OVO", "Tunai", "Arisan"])
    }

    @Test func getWalletTransactionsIncludesBothSidesNewestFirst() async throws {
        let walletID = UUID()
        let old = Fixtures.make(date: startDate.addingTimeInterval(-oneHour), walletID: walletID)
        let incoming = Fixtures.make(date: startDate.addingTimeInterval(oneHour), kind: .transfer, walletID: UUID(), destinationWalletID: walletID)
        let newest = Fixtures.make(amount: nil, date: startDate.addingTimeInterval(2 * oneHour), parseResult: .unrecognized, walletID: walletID)
        let elsewhere = Fixtures.make(walletID: UUID())
        let transactions = FakeTransactionRepository([old, elsewhere, incoming, newest])

        let rows = try await GetWalletTransactions(transactions: transactions)(walletID: walletID)

        #expect(rows.map(\.id) == [newest.id, incoming.id, old.id])
    }

    // MARK: - Adjust

    @Test func adjustToSameBalanceCreatesNothing() async throws {
        let wallet = makeWallet(openingBalance: 80_000)
        let transactions = FakeTransactionRepository([Fixtures.make(walletID: UUID())])
        let adjust = AdjustWalletBalance(wallets: FakeWalletRepository([wallet]), transactions: transactions, now: clock(startDate))

        let adjustment = try await adjust(walletID: wallet.id, actualBalance: 80_000)

        #expect(adjustment == nil)
        #expect(await transactions.all().count == 1)
    }

    @Test func adjustLowerCreatesNegativeAdjustment() async throws {
        let wallet = makeWallet(openingBalance: 100_000)
        let spent = Fixtures.make(amount: 20_000, date: startDate, status: .confirmed, kind: .expense, walletID: wallet.id)
        let wallets = FakeWalletRepository([wallet])
        let transactions = FakeTransactionRepository([spent])
        let adjustmentDate = startDate.addingTimeInterval(oneHour)
        let adjust = AdjustWalletBalance(wallets: wallets, transactions: transactions, now: clock(adjustmentDate))

        let adjustment = try #require(try await adjust(walletID: wallet.id, actualBalance: 75_000))

        #expect(adjustment.amount == -5_000)
        #expect(adjustment.kind == .adjustment)
        #expect(adjustment.walletID == wallet.id)
        #expect(adjustment.date == adjustmentDate)
        #expect(adjustment.status == .confirmed)
        #expect(adjustment.source == .manual)
        #expect(adjustment.parseResult == .ok)
        let balances = try await GetWalletBalances(wallets: wallets, transactions: transactions)()
        #expect(balances.first?.balance == 75_000)
    }

    @Test func adjustUnknownWalletThrowsNotFound() async throws {
        let adjust = AdjustWalletBalance(wallets: FakeWalletRepository(), transactions: FakeTransactionRepository(), now: clock(startDate))
        await #expect(throws: DomainError.notFound) {
            try await adjust(walletID: UUID(), actualBalance: 1_000)
        }
    }

    // MARK: - Delete

    @Test func deleteWalletInUse() async throws {
        let used = makeWallet(name: "GoPay", type: .ewallet)
        let unused = makeWallet(name: "OVO", type: .ewallet)
        let wallets = FakeWalletRepository([used, unused])
        let transfer = Fixtures.make(kind: .transfer, walletID: UUID(), destinationWalletID: used.id)
        let deleteWallet = DeleteWallet(wallets: wallets, transactions: FakeTransactionRepository([transfer]))

        await #expect(throws: DomainError.walletInUse) {
            try await deleteWallet(id: used.id)
        }
        try await deleteWallet(id: unused.id)

        #expect(await wallets.all().map(\.id) == [used.id])
    }

    // MARK: - Transfer

    @Test func addTransferRejectsSameWallet() async throws {
        let wallet = makeWallet()
        let transactions = FakeTransactionRepository()
        let addTransfer = AddTransfer(transactions: transactions, wallets: FakeWalletRepository([wallet]), now: clock(startDate))

        await #expect(throws: DomainError.sameWallet) {
            try await addTransfer(fromWalletID: wallet.id, toWalletID: wallet.id, amount: 1_000, note: nil, date: startDate)
        }
        await #expect(throws: DomainError.invalidAmount) {
            try await addTransfer(fromWalletID: wallet.id, toWalletID: UUID(), amount: 0, note: nil, date: startDate)
        }
        await #expect(throws: DomainError.notFound) {
            try await addTransfer(fromWalletID: wallet.id, toWalletID: UUID(), amount: 1_000, note: nil, date: startDate)
        }
        #expect(await transactions.all().isEmpty)
    }

    @Test func addTransferMovesBothBalances() async throws {
        let bca = makeWallet(name: "BCA", openingBalance: 100_000)
        let gopay = makeWallet(name: "GoPay", type: .ewallet, openingBalance: 10_000)
        let wallets = FakeWalletRepository([bca, gopay])
        let transactions = FakeTransactionRepository()
        let addTransfer = AddTransfer(transactions: transactions, wallets: wallets, now: clock(startDate))

        let transfer = try await addTransfer(fromWalletID: bca.id, toWalletID: gopay.id, amount: 25_000, note: "Top up", date: startDate)

        #expect(transfer.kind == .transfer)
        #expect(transfer.status == .confirmed)
        #expect(transfer.source == .manual)
        #expect(transfer.parseResult == .ok)
        #expect(transfer.note == "Top up")
        let balances = try await GetWalletBalances(wallets: wallets, transactions: transactions)()
        #expect(balances.first { $0.wallet.id == bca.id }?.balance == 75_000)
        #expect(balances.first { $0.wallet.id == gopay.id }?.balance == 35_000)
    }

    @Test func scannedTransferKeepsSource() async throws {
        let bca = makeWallet(name: "BCA", openingBalance: 100_000)
        let gopay = makeWallet(name: "GoPay", type: .ewallet, openingBalance: 10_000)
        let transactions = FakeTransactionRepository()
        let addTransfer = AddTransfer(transactions: transactions, wallets: FakeWalletRepository([bca, gopay]), now: clock(startDate))

        _ = try await addTransfer(
            fromWalletID: bca.id, toWalletID: gopay.id, amount: 25_000, note: nil, date: startDate, source: .scan
        )

        #expect(await transactions.all().map(\.source) == [.scan])
    }

    // MARK: - Migration

    @Test func migrateToWalletsAssignsNotificationsOnly() async throws {
        let first = Fixtures.make(source: .notification)
        let second = Fixtures.make(amount: nil, parseResult: .unrecognized, kind: nil, source: .notification)
        let manual = Fixtures.make(status: .confirmed, source: .manual)
        let transactions = FakeTransactionRepository([first, second, manual])
        let migrate = MigrateToWallets(wallets: FakeWalletRepository(), transactions: transactions, now: clock(startDate))

        let bca = try await migrate(currentBalance: 500_000)

        #expect(bca.sourceAppNames == ["myBCA"])
        #expect(bca.openingBalance == 500_000)
        let stored = await transactions.all()
        #expect(stored.first { $0.id == first.id }?.walletID == bca.id)
        #expect(stored.first { $0.id == second.id }?.walletID == bca.id)
        #expect(stored.first { $0.id == manual.id }?.walletID == nil)
        #expect(await transactions.saveAllCount == 1)
        #expect(await transactions.saveCount == 0)
    }

    @Test func migrateToWalletsIsIdempotent() async throws {
        let notification = Fixtures.make(source: .notification)
        let wallets = FakeWalletRepository()
        let transactions = FakeTransactionRepository([notification])

        let first = try await MigrateToWallets(wallets: wallets, transactions: transactions, now: clock(startDate))(currentBalance: 500_000)
        let later = startDate.addingTimeInterval(oneHour)
        let second = try await MigrateToWallets(wallets: wallets, transactions: transactions, now: clock(later))(currentBalance: 900_000)

        #expect(second.id == first.id)
        let stored = await wallets.all()
        #expect(stored.count == 1)
        #expect(stored.first?.openingBalance == 500_000)
        #expect(stored.first?.balanceStartDate == startDate)
        #expect(await transactions.all().first?.walletID == first.id)
        #expect(await transactions.saveAllCount == 1)
        #expect(await transactions.saveCount == 0)
    }

    // MARK: - Source apps

    @Test func sourceAppsAreTrimmedAndDeduplicated() async throws {
        let gopay = makeWallet(name: "GoPay", type: .ewallet)
        let wallets = FakeWalletRepository([gopay])
        let updateSourceApps = UpdateWalletSourceApps(wallets: wallets)

        let updated = try await updateSourceApps(
            walletID: gopay.id,
            appNames: [" GoPay ", "gopay", "", "Gojek"]
        )

        #expect(updated.sourceAppNames == ["GoPay", "Gojek"])
        #expect(await wallets.wallet(id: gopay.id)?.sourceAppNames == ["GoPay", "Gojek"])
    }

    @Test func sourceAppOfAnotherWalletIsRefused() async throws {
        let bca = makeWallet(name: "BCA", sourceAppNames: ["myBCA"])
        let gopay = makeWallet(name: "GoPay", type: .ewallet, sourceAppNames: ["GoPay"])
        let wallets = FakeWalletRepository([bca, gopay])
        let updateSourceApps = UpdateWalletSourceApps(wallets: wallets)

        await #expect(throws: DomainError.sourceAppInUse) {
            try await updateSourceApps(walletID: gopay.id, appNames: ["MYBCA"])
        }
        #expect(await wallets.wallet(id: gopay.id)?.sourceAppNames == ["GoPay"])
    }

    @Test func walletKeepsItsOwnSourceApps() async throws {
        let bca = makeWallet(name: "BCA", sourceAppNames: ["myBCA"])
        let wallets = FakeWalletRepository([bca])
        let updateSourceApps = UpdateWalletSourceApps(wallets: wallets)

        let updated = try await updateSourceApps(
            walletID: bca.id,
            appNames: ["MYBCA", "BCA mobile"]
        )

        #expect(updated.sourceAppNames == ["MYBCA", "BCA mobile"])
        #expect(await wallets.wallet(id: bca.id)?.sourceAppNames == ["MYBCA", "BCA mobile"])
    }

    @Test func unknownWalletThrowsNotFound() async throws {
        let updateSourceApps = UpdateWalletSourceApps(wallets: FakeWalletRepository())

        await #expect(throws: DomainError.notFound) {
            try await updateSourceApps(walletID: UUID(), appNames: ["myBCA"])
        }
    }
}

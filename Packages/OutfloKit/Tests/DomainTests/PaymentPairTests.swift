//
//  PaymentPairTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct PaymentPairTests {
    private typealias Fixtures = TransactionFixtures
    private let walletID = UUID()
    private let bankCategory = UUID()
    private let merchantCategory = UUID()

    private func mergedCategory(recognizedGuessed: Bool, detailGuessed: Bool, recognizedFirst: Bool) throws -> UUID? {
        let recognized = Fixtures.make(
            categoryID: bankCategory, walletID: walletID, label: "Groceries", categoryGuessed: recognizedGuessed
        )
        let detail = Fixtures.make(
            categoryID: merchantCategory, parseResult: .unrecognized, walletID: walletID,
            label: "Indomaret", categoryGuessed: detailGuessed
        )
        let pair = recognizedFirst
            ? PaymentPair(first: recognized, second: detail)
            : PaymentPair(first: detail, second: recognized)
        return try #require(pair).merged.categoryID
    }

    @Test(arguments: [true, false])
    func bankCategoryWins(recognizedFirst: Bool) throws {
        #expect(try mergedCategory(recognizedGuessed: false, detailGuessed: false, recognizedFirst: recognizedFirst) == bankCategory)
        #expect(try mergedCategory(recognizedGuessed: true, detailGuessed: true, recognizedFirst: recognizedFirst) == bankCategory)
    }

    /// The owner's rule for the merchant is better than falling back to Other.
    @Test(arguments: [true, false])
    func merchantRuleBeatsAGuess(recognizedFirst: Bool) throws {
        #expect(try mergedCategory(recognizedGuessed: true, detailGuessed: false, recognizedFirst: recognizedFirst) == merchantCategory)
    }

    // MARK: - Changes made in the app during a merge

    /// The form saves the copy it opened with, so a merge that landed meanwhile must survive the save.
    @Test func savingAnOpenFormKeepsTheMerge() async throws {
        let opened = Fixtures.make(
            categoryID: merchantCategory, parseResult: .unrecognized, walletID: walletID,
            label: "Indomaret", categoryGuessed: true
        )
        let groceries = Domain.Category(
            id: bankCategory, name: "Groceries", origin: .user, colorKey: .pink, symbolName: CategoryCatalog.defaultSymbolName
        )
        let diary = Fixtures.make(categoryID: groceries.id, walletID: walletID, label: "Groceries")
        let merged = try #require(PaymentPair(first: opened, second: diary)).merged
        let repository = FakeTransactionRepository([merged])
        let update = UpdateTransaction(transactions: repository, categories: FakeCategoryRepository([groceries]), moneyOwed: FakeMoneyOwedRepository())
        var edited = opened
        edited.amount = 11_000

        try await update(edited)

        var expected = merged
        expected.amount = 11_000
        #expect(await repository.all() == [expected])
    }

    @Test func savingAnOpenFormKeepsTheOwnersEdits() async throws {
        let opened = Fixtures.make(parseResult: .unrecognized, walletID: walletID, label: "Indomaret")
        let snacks = Domain.Category(
            id: merchantCategory, name: "Snacks", origin: .user, colorKey: .pink, symbolName: CategoryCatalog.defaultSymbolName
        )
        let diary = Fixtures.make(categoryID: bankCategory, walletID: walletID, label: "Groceries")
        let merged = try #require(PaymentPair(first: opened, second: diary)).merged
        let repository = FakeTransactionRepository([merged])
        let update = UpdateTransaction(transactions: repository, categories: FakeCategoryRepository([snacks]), moneyOwed: FakeMoneyOwedRepository())
        var edited = opened
        edited.categoryID = snacks.id
        edited.note = "Air minum"

        try await update(edited)

        let saved = try #require(await repository.all().first)
        #expect(saved.categoryID == snacks.id)
        #expect(saved.note == "Air minum")
        #expect(saved.pairedRawText == merged.pairedRawText)
    }

    @Test(arguments: [true, false])
    func mergeNeverUndoesADeleteOrConfirm(deletes: Bool) async throws {
        let wallet = Wallet(
            name: "BCA", type: .bank, colorKey: .blue, symbolName: "building.columns", openingBalance: 0,
            balanceStartDate: Fixtures.referenceDate, sourceAppNames: [IntakeRules.bcaAppName]
        )
        let detail = Fixtures.make(parseResult: .unrecognized, walletID: wallet.id, label: "Indomaret")
        let repository = FakeTransactionRepository([detail])
        let body = "You spent IDR 10,000.00 at Groceries."
        let intake = LogTransactionFromNotification(
            transactions: repository,
            categories: FakeCategoryRepository(),
            categoryRules: FakeCategoryRuleRepository(),
            wallets: InterruptingWalletRepository(wallet: wallet) {
                if deletes {
                    await repository.delete(id: detail.id)
                } else {
                    try await ConfirmTransaction(transactions: repository)(id: detail.id)
                }
            },
            intakeStatus: FakeIntakeStatusRepository(),
            bankParsers: [FakeParser(outcomes: [body: .transaction(kind: .expense, amount: 10_000, label: "Groceries")])],
            genericReader: FakeGenericReader(),
            now: { Fixtures.referenceDate }
        )

        _ = try await intake(IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: Fixtures.referenceDate))

        let stored = await repository.all()
        #expect(stored.contains { $0.rawText == body })
        #expect(stored.first { $0.id == detail.id }?.status == (deletes ? nil : .confirmed))
    }
}

/// Runs `interruption` while intake looks up the wallet, as if the owner acted in the app at that moment.
private struct InterruptingWalletRepository: WalletRepository {
    let wallet: Wallet
    let interruption: @Sendable () async throws -> Void

    func all() async throws -> [Wallet] {
        try await interruption()
        return [wallet]
    }

    func wallet(id: UUID) -> Wallet? { wallet }
    func save(_ wallet: Wallet) {}
    func delete(id: UUID) {}
}

//
//  ReceiptMatchTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct ReceiptMatchTests {
    private typealias Fixtures = TransactionFixtures

    private static let amount: Decimal = 45_000
    private static let store = "WARUNG BU TINI"
    private let receiptDate = Fixtures.referenceDate
    private let presets = Fixtures.presetCategories(CategoryPresets.defaultSelection)

    private func category(_ presetKey: String, kind: CategoryKind) throws -> Domain.Category {
        try #require(presets.first { $0.kind == kind && $0.presetKey == presetKey })
    }

    private func match(in transactions: [Transaction]) async throws -> Transaction? {
        try await FindReceiptMatch(transactions: FakeTransactionRepository(transactions))(
            amount: Self.amount, date: receiptDate
        )
    }

    private func merge(
        _ matched: Transaction,
        in repository: FakeTransactionRepository,
        store: String? = nil,
        note: String? = nil,
        categoryID: UUID? = nil,
        walletID: UUID? = nil
    ) async throws -> Transaction {
        try await MergeReceipt(transactions: repository, categories: FakeCategoryRepository(presets))(
            into: matched, store: store, note: note, categoryID: categoryID, walletID: walletID
        )
    }

    // MARK: - Finding a match

    @Test func matchesSameAmountWithinWindow() async throws {
        let payment = Fixtures.make(amount: Self.amount, date: receiptDate.addingTimeInterval(-60 * 60))
        #expect(try await match(in: [payment]) == payment)
    }

    @Test(arguments: [-1.0, 1.0])
    func matchWindowIncludesItsEdge(direction: Double) async throws {
        let edge = TimeInterval(3 * 60 * 60)
        let atEdge = Fixtures.make(amount: Self.amount, date: receiptDate.addingTimeInterval(direction * edge))
        let pastEdge = Fixtures.make(amount: Self.amount, date: receiptDate.addingTimeInterval(direction * (edge + 1)))
        #expect(try await match(in: [atEdge]) == atEdge)
        #expect(try await match(in: [pastEdge]) == nil)
    }

    @Test func matchesConfirmedNotification() async throws {
        let payment = Fixtures.make(amount: Self.amount, status: .confirmed)
        #expect(try await match(in: [payment]) == payment)
    }

    @Test func ignoresManualScanIncomeAndPromoRows() async throws {
        var promo = Fixtures.make(amount: Self.amount)
        promo.possiblePromo = true
        let others = [
            Fixtures.make(amount: Self.amount, source: .manual),
            Fixtures.make(amount: Self.amount, source: .scan),
            Fixtures.make(amount: Self.amount, kind: .income),
            Fixtures.make(amount: Self.amount, kind: .transfer),
            Fixtures.make(amount: Self.amount, kind: nil),
            promo,
        ]
        for other in others {
            #expect(try await match(in: [other]) == nil)
        }
    }

    @Test func ignoresOtherAmounts() async throws {
        #expect(try await match(in: [Fixtures.make(amount: 45_001), Fixtures.make(amount: nil)]) == nil)
    }

    @Test func closestMatchWins() async throws {
        let far = Fixtures.make(amount: Self.amount, date: receiptDate.addingTimeInterval(-600))
        let near = Fixtures.make(amount: Self.amount, date: receiptDate.addingTimeInterval(300))
        #expect(try await match(in: [far, near]) == near)
        #expect(try await match(in: [near, far]) == near)
    }

    @Test func equallyCloseMatchesAreOrderedByID() async throws {
        let before = Fixtures.make(amount: Self.amount, date: receiptDate.addingTimeInterval(-300))
        let after = Fixtures.make(amount: Self.amount, date: receiptDate.addingTimeInterval(300))
        let expected = before.id.uuidString < after.id.uuidString ? before : after
        #expect(try await match(in: [before, after]) == expected)
        #expect(try await match(in: [after, before]) == expected)
    }

    // MARK: - Merging

    @Test func mergeConfirmsWithoutNewRow() async throws {
        let payment = Fixtures.make(amount: Self.amount, label: "Food & Beverage")
        let repository = FakeTransactionRepository([payment])

        let merged = try await merge(payment, in: repository, store: Self.store)

        var expected = payment
        expected.status = .confirmed
        expected.note = Self.store
        #expect(merged == expected)
        #expect(await repository.all() == [expected])
    }

    @Test func mergeKeepsExistingNote() async throws {
        let payment = Fixtures.make(amount: Self.amount, note: "lunch")
        let merged = try await merge(
            payment, in: FakeTransactionRepository([payment]), store: Self.store, note: "with Rani"
        )
        #expect(merged.note == "lunch · WARUNG BU TINI · with Rani")
    }

    @Test func noteDoesNotRepeatStore() {
        #expect(ReceiptNote.combined(existing: "Warung Bu Tini", store: Self.store, note: nil) == "Warung Bu Tini")
    }

    @Test func emptyNotePartsAreDropped() {
        #expect(ReceiptNote.combined(existing: nil, store: "  ", note: " lunch ") == "lunch")
        #expect(ReceiptNote.combined(existing: "", store: nil, note: " ") == nil)
    }

    @Test func mergeKeepsWalletAndCategoryUnlessGiven() async throws {
        let other = try category(CategoryPresets.otherKey, kind: .expense)
        let food = try category("food", kind: .expense)
        let payment = Fixtures.make(
            amount: Self.amount, categoryID: other.id, walletID: UUID(), categoryGuessed: true
        )

        let kept = try await merge(payment, in: FakeTransactionRepository([payment]), walletID: UUID())
        #expect(kept.walletID == payment.walletID)
        #expect(kept.categoryID == other.id)
        #expect(kept.categoryGuessed)

        let changed = try await merge(payment, in: FakeTransactionRepository([payment]), categoryID: food.id)
        #expect(changed.categoryID == food.id)
        #expect(!changed.categoryGuessed)
    }

    @Test func mergeFillsMissingWallet() async throws {
        let payment = Fixtures.make(amount: Self.amount)
        let walletID = UUID()
        let merged = try await merge(payment, in: FakeTransactionRepository([payment]), walletID: walletID)
        #expect(merged.walletID == walletID)
    }

    @Test func mergeRejectsUnusableCategory() async throws {
        let salary = try category("salary", kind: .income)
        let payment = Fixtures.make(amount: Self.amount)
        let repository = FakeTransactionRepository([payment])

        await #expect(throws: DomainError.categoryKindMismatch) {
            try await merge(payment, in: repository, categoryID: salary.id)
        }
        await #expect(throws: DomainError.notFound) {
            try await merge(payment, in: repository, categoryID: UUID())
        }
        #expect(await repository.all() == [payment])
    }

    @Test func mergeOfChangedTransactionChangesNothing() async throws {
        let payment = Fixtures.make(amount: Self.amount)
        var edited = payment
        edited.note = "edited meanwhile"
        let repository = FakeTransactionRepository([edited])

        await #expect(throws: DomainError.notFound) {
            try await merge(payment, in: repository, store: Self.store)
        }
        #expect(await repository.all() == [edited])
    }

    @Test func mergeOfDeletedTransactionAddsNothing() async throws {
        let payment = Fixtures.make(amount: Self.amount)
        let repository = FakeTransactionRepository()

        await #expect(throws: DomainError.notFound) {
            try await merge(payment, in: repository, store: Self.store)
        }
        #expect(await repository.all().isEmpty)
    }

    // MARK: - Merging a transfer

    private func makeWallet(_ name: String) -> Wallet {
        Wallet(
            name: name, type: .bank, colorKey: .blue, symbolName: "building.columns.fill",
            openingBalance: 100_000, balanceStartDate: receiptDate.addingTimeInterval(-60)
        )
    }

    @Test func transferMergeTurnsTheExpenseIntoATransfer() async throws {
        let bca = makeWallet("BCA")
        let gopay = makeWallet("GoPay")
        let wallets = FakeWalletRepository([bca, gopay])
        let payment = Fixtures.make(
            amount: Self.amount, categoryID: UUID(), note: "top up", walletID: bca.id, label: "Account Transfer", categoryGuessed: true
        )
        let repository = FakeTransactionRepository([payment])

        let merged = try await MergeScannedTransfer(transactions: repository, wallets: wallets)(
            into: payment, note: "December", fromWalletID: nil, toWalletID: gopay.id
        )

        var expected = payment
        expected.kind = .transfer
        expected.destinationWalletID = gopay.id
        expected.categoryID = nil
        expected.categoryGuessed = false
        expected.note = "top up · December"
        expected.status = .confirmed
        #expect(merged == expected)
        #expect(await repository.all() == [expected])
        // The money leaves BCA once and arrives at GoPay once.
        let balances = try await GetWalletBalances(wallets: wallets, transactions: repository)()
        #expect(balances.first { $0.wallet.id == bca.id }?.balance == 55_000)
        #expect(balances.first { $0.wallet.id == gopay.id }?.balance == 145_000)
    }

    @Test func transferMergeUsesFormWalletOnlyWhenNotificationHasNone() async throws {
        let bca = makeWallet("BCA")
        let jago = makeWallet("Jago")
        let gopay = makeWallet("GoPay")
        let wallets = FakeWalletRepository([bca, jago, gopay])
        let withWallet = Fixtures.make(amount: Self.amount, walletID: bca.id)
        let withoutWallet = Fixtures.make(amount: Self.amount)
        let merge = MergeScannedTransfer(
            transactions: FakeTransactionRepository([withWallet, withoutWallet]), wallets: wallets
        )

        let kept = try await merge(into: withWallet, note: nil, fromWalletID: jago.id, toWalletID: gopay.id)
        let filled = try await merge(into: withoutWallet, note: nil, fromWalletID: jago.id, toWalletID: gopay.id)

        #expect(kept.walletID == bca.id)
        #expect(filled.walletID == jago.id)
    }

    @Test func impossibleTransferMergeChangesNothing() async throws {
        let bca = makeWallet("BCA")
        let gopay = makeWallet("GoPay")
        let payment = Fixtures.make(amount: Self.amount, walletID: bca.id)
        let unassigned = Fixtures.make(amount: Self.amount)
        var stale = payment
        stale.note = "older"
        let repository = FakeTransactionRepository([payment, unassigned])
        let merge = MergeScannedTransfer(transactions: repository, wallets: FakeWalletRepository([bca, gopay]))

        await #expect(throws: DomainError.sameWallet) {
            try await merge(into: payment, note: nil, fromWalletID: nil, toWalletID: bca.id)
        }
        await #expect(throws: DomainError.missingWallet) {
            try await merge(into: unassigned, note: nil, fromWalletID: nil, toWalletID: gopay.id)
        }
        await #expect(throws: DomainError.notFound) {
            try await merge(into: payment, note: nil, fromWalletID: nil, toWalletID: UUID())
        }
        await #expect(throws: DomainError.notFound) {
            try await merge(into: stale, note: nil, fromWalletID: nil, toWalletID: gopay.id)
        }
        #expect(await repository.all() == [payment, unassigned])
    }

    // MARK: - Saving separately

    @Test func scannedExpenseKeepsSourceAndLabel() async throws {
        let food = try category("food", kind: .expense)
        let repository = FakeTransactionRepository()
        let add = AddManualTransaction(
            transactions: repository, categories: FakeCategoryRepository(presets), now: { Fixtures.referenceDate }
        )

        let saved = try await add(
            kind: .expense, amount: Self.amount, categoryID: food.id, walletID: nil, note: nil, date: receiptDate,
            label: Self.store, source: .scan
        )

        #expect(saved.source == .scan)
        #expect(saved.label == Self.store)
        #expect(saved.status == .confirmed)
        #expect(await repository.all() == [saved])
    }
}

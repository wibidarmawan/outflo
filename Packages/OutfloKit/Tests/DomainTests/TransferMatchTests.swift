//
//  TransferMatchTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct TransferMatchTests {
    private let baseDate = Date(timeIntervalSince1970: 1_800_000_000)
    private let bca = Wallet(
        name: "BCA",
        type: .bank,
        colorKey: .blue,
        symbolName: "building.columns",
        openingBalance: 1_000_000,
        balanceStartDate: Date(timeIntervalSince1970: 1_700_000_000)
    )
    private let goPay = Wallet(
        name: "GoPay",
        type: .ewallet,
        colorKey: .teal,
        symbolName: "wallet.bifold",
        openingBalance: 500_000,
        balanceStartDate: Date(timeIntervalSince1970: 1_700_000_000)
    )
    private let feesCategory = Domain.Category(
        name: "Fees",
        origin: .preset,
        colorKey: .yellow,
        symbolName: "percent",
        kind: .expense,
        presetKey: "fees"
    )
    private let otherExpenseCategory = Domain.Category(
        name: "Other",
        origin: .preset,
        colorKey: .indigo,
        symbolName: "square.grid.2x2.fill",
        kind: .expense,
        presetKey: CategoryPresets.otherKey
    )

    private func makeRow(
        kind: TransactionKind?,
        amount: Decimal?,
        date: Date,
        walletID: UUID?,
        status: TransactionStatus = .pending,
        source: TransactionSource = .notification,
        rawText: String? = "notification body"
    ) -> Transaction {
        Transaction(
            amount: amount,
            date: date,
            status: status,
            source: source,
            parseResult: .ok,
            rawText: rawText,
            createdAt: date,
            kind: kind,
            walletID: walletID
        )
    }

    // MARK: - Finding matches

    @Test func pairsExpenseAndIncomeAcrossWallets() async throws {
        let outgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: bca.id)
        let incoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        let transactions = FakeTransactionRepository([outgoing, incoming])
        let find = FindTransferMatches(transactions: transactions, dismissals: FakeTransferDismissalRepository())

        let matches = try await find()

        #expect(matches == [TransferMatch(outgoing: outgoing, incoming: incoming)])
        #expect(matches.first?.fee == 1_000)
    }

    @Test func matchWindowIncludesItsEdge() async throws {
        let outgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: bca.id)
        let atEdge = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(600), walletID: goPay.id)
        let pastEdge = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(601), walletID: goPay.id)

        let atEdgeMatches = try await FindTransferMatches(
            transactions: FakeTransactionRepository([outgoing, atEdge]),
            dismissals: FakeTransferDismissalRepository()
        )()
        let pastEdgeMatches = try await FindTransferMatches(
            transactions: FakeTransactionRepository([outgoing, pastEdge]),
            dismissals: FakeTransferDismissalRepository()
        )()

        #expect(atEdgeMatches.count == 1)
        #expect(pastEdgeMatches.isEmpty)
    }

    @Test func feeToleranceIncludesItsEdge() async throws {
        let incoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        let atEdge = makeRow(kind: .expense, amount: 110_000, date: baseDate, walletID: bca.id)
        let pastEdge = makeRow(kind: .expense, amount: 110_001, date: baseDate, walletID: bca.id)

        let atEdgeMatches = try await FindTransferMatches(
            transactions: FakeTransactionRepository([atEdge, incoming]),
            dismissals: FakeTransferDismissalRepository()
        )()
        let pastEdgeMatches = try await FindTransferMatches(
            transactions: FakeTransactionRepository([pastEdge, incoming]),
            dismissals: FakeTransferDismissalRepository()
        )()

        #expect(atEdgeMatches.count == 1)
        #expect(atEdgeMatches.first?.fee == 10_000)
        #expect(pastEdgeMatches.isEmpty)
    }

    @Test func incomeAboveExpenseIsNoMatch() async throws {
        let outgoing = makeRow(kind: .expense, amount: 100_000, date: baseDate, walletID: bca.id)
        let incoming = makeRow(kind: .income, amount: 101_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        let find = FindTransferMatches(
            transactions: FakeTransactionRepository([outgoing, incoming]),
            dismissals: FakeTransferDismissalRepository()
        )

        #expect(try await find().isEmpty)
    }

    @Test func sameWalletIsNoMatch() async throws {
        let outgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: bca.id)
        let incoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(120), walletID: bca.id)
        let find = FindTransferMatches(
            transactions: FakeTransactionRepository([outgoing, incoming]),
            dismissals: FakeTransferDismissalRepository()
        )

        #expect(try await find().isEmpty)
    }

    @Test func missingWalletIsNoMatch() async throws {
        let outgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: nil)
        let incoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        let find = FindTransferMatches(
            transactions: FakeTransactionRepository([outgoing, incoming]),
            dismissals: FakeTransferDismissalRepository()
        )

        #expect(try await find().isEmpty)
    }

    @Test func confirmedOrManualRowIsNoMatch() async throws {
        let pendingOutgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: bca.id)
        let confirmedIncoming = makeRow(
            kind: .income,
            amount: 100_000,
            date: baseDate.addingTimeInterval(120),
            walletID: goPay.id,
            status: .confirmed
        )
        let manualIncoming = makeRow(
            kind: .income,
            amount: 100_000,
            date: baseDate.addingTimeInterval(120),
            walletID: goPay.id,
            source: .manual
        )

        let confirmedMatches = try await FindTransferMatches(
            transactions: FakeTransactionRepository([pendingOutgoing, confirmedIncoming]),
            dismissals: FakeTransferDismissalRepository()
        )()
        let manualMatches = try await FindTransferMatches(
            transactions: FakeTransactionRepository([pendingOutgoing, manualIncoming]),
            dismissals: FakeTransferDismissalRepository()
        )()

        #expect(confirmedMatches.isEmpty)
        #expect(manualMatches.isEmpty)
    }

    @Test func closestPairWinsAndRowsAreUsedOnce() async throws {
        let outgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: bca.id)
        let closerIncoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(60), walletID: goPay.id)
        let fartherIncoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(300), walletID: goPay.id)
        let find = FindTransferMatches(
            transactions: FakeTransactionRepository([outgoing, fartherIncoming, closerIncoming]),
            dismissals: FakeTransferDismissalRepository()
        )

        let matches = try await find()

        #expect(matches == [TransferMatch(outgoing: outgoing, incoming: closerIncoming)])
    }

    @Test func dismissedPairIsNotOffered() async throws {
        let outgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: bca.id)
        let incoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        let dismissals = FakeTransferDismissalRepository()
        let find = FindTransferMatches(
            transactions: FakeTransactionRepository([outgoing, incoming]),
            dismissals: dismissals
        )
        let dismiss = DismissTransferMatch(dismissals: dismissals)

        let match = try #require(try await find().first)
        dismiss(match)

        #expect(try await find().isEmpty)
    }

    @Test func possiblePromoIsNoMatch() async throws {
        let outgoing = makeRow(kind: .expense, amount: 55_000, date: baseDate, walletID: bca.id)
        var promo = makeRow(kind: .income, amount: 50_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        promo.possiblePromo = true
        let find = FindTransferMatches(
            transactions: FakeTransactionRepository([outgoing, promo]),
            dismissals: FakeTransferDismissalRepository()
        )

        #expect(try await find().isEmpty)
    }

    // MARK: - Merging matches

    @Test func mergeMakesTransferAndFee() async throws {
        let outgoing = makeRow(
            kind: .expense,
            amount: 101_000,
            date: baseDate,
            walletID: bca.id,
            rawText: "BCA outgoing"
        )
        let incoming = makeRow(
            kind: .income,
            amount: 100_000,
            date: baseDate.addingTimeInterval(120),
            walletID: goPay.id,
            rawText: "GoPay incoming"
        )
        let transactions = FakeTransactionRepository([outgoing, incoming])
        let categories = FakeCategoryRepository([feesCategory, otherExpenseCategory])
        let merge = MergeTransferMatch(transactions: transactions, categories: categories)

        try await merge(TransferMatch(outgoing: outgoing, incoming: incoming))

        let stored = await transactions.all()
        #expect(stored.count == 2)
        #expect(await transactions.transaction(id: incoming.id) == nil)
        #expect(await transactions.saveAllCount == 1)

        let transfer = try #require(await transactions.transaction(id: outgoing.id))
        #expect(transfer.kind == .transfer)
        #expect(transfer.walletID == bca.id)
        #expect(transfer.destinationWalletID == goPay.id)
        #expect(transfer.amount == 100_000)
        #expect(transfer.status == .confirmed)
        #expect(transfer.categoryID == nil)
        #expect(transfer.categoryGuessed == false)
        #expect(transfer.counterpartRawText == "GoPay incoming")

        let feeExpense = try #require(stored.first { $0.id != outgoing.id })
        #expect(feeExpense.kind == .expense)
        #expect(feeExpense.amount == 1_000)
        #expect(feeExpense.date == outgoing.date)
        #expect(feeExpense.walletID == bca.id)
        #expect(feeExpense.categoryID == feesCategory.id)
        #expect(feeExpense.status == .confirmed)
        #expect(feeExpense.source == .manual)
        #expect(feeExpense.parseResult == .ok)
    }

    @Test func mergeKeepsWalletBalances() async throws {
        let outgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: bca.id)
        let incoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        let transactions = FakeTransactionRepository([outgoing, incoming])
        let categories = FakeCategoryRepository([feesCategory, otherExpenseCategory])

        let before = await transactions.all()
        let bcaBefore = bca.balance(applying: before)
        let goPayBefore = goPay.balance(applying: before)

        try await MergeTransferMatch(transactions: transactions, categories: categories)(
            TransferMatch(outgoing: outgoing, incoming: incoming)
        )

        let after = await transactions.all()
        #expect(bca.balance(applying: after) == bcaBefore)
        #expect(goPay.balance(applying: after) == goPayBefore)
    }

    @Test func mergeWithoutFeeAddsNoExpense() async throws {
        let outgoing = makeRow(kind: .expense, amount: 100_000, date: baseDate, walletID: bca.id)
        let incoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        let transactions = FakeTransactionRepository([outgoing, incoming])
        let categories = FakeCategoryRepository([feesCategory, otherExpenseCategory])

        try await MergeTransferMatch(transactions: transactions, categories: categories)(
            TransferMatch(outgoing: outgoing, incoming: incoming)
        )

        let stored = await transactions.all()
        #expect(stored.count == 1)
        #expect(stored.first?.id == outgoing.id)
        #expect(stored.first?.kind == .transfer)
        #expect(stored.first?.amount == 100_000)
    }

    @Test func mergeFeeFallsBackToOther() async throws {
        let outgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: bca.id)
        let incoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        let transactions = FakeTransactionRepository([outgoing, incoming])
        let categories = FakeCategoryRepository([otherExpenseCategory])

        try await MergeTransferMatch(transactions: transactions, categories: categories)(
            TransferMatch(outgoing: outgoing, incoming: incoming)
        )

        let feeExpense = try #require(await transactions.all().first { $0.id != outgoing.id })
        #expect(feeExpense.categoryID == otherExpenseCategory.id)
    }

    @Test func mergeOfStaleMatchChangesNothing() async throws {
        let outgoing = makeRow(kind: .expense, amount: 101_000, date: baseDate, walletID: bca.id)
        let incoming = makeRow(kind: .income, amount: 100_000, date: baseDate.addingTimeInterval(120), walletID: goPay.id)
        let transactions = FakeTransactionRepository([outgoing, incoming])
        let categories = FakeCategoryRepository([feesCategory, otherExpenseCategory])
        let match = TransferMatch(outgoing: outgoing, incoming: incoming)

        var confirmedIncoming = incoming
        confirmedIncoming.status = .confirmed
        await transactions.save(confirmedIncoming)
        let beforeMerge = await transactions.all()

        await #expect(throws: DomainError.notFound) {
            try await MergeTransferMatch(transactions: transactions, categories: categories)(match)
        }
        #expect(await transactions.all() == beforeMerge)
    }
}

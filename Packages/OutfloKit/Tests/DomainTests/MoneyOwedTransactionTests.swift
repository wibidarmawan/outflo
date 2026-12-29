//
//  MoneyOwedTransactionTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 29/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct MoneyOwedTransactionTests {
    // MARK: - Fixtures

    private let calendar = TransactionFixtures.jakartaCalendar
    private let wallet = Wallet(
        name: "BCA",
        type: .bank,
        colorKey: .blue,
        symbolName: "building.columns.fill",
        openingBalance: 1_000_000,
        balanceStartDate: TransactionFixtures.jakarta(2026, 12, 1)
    )
    private let budi = MoneyOwed(name: "Budi", remainingAmount: 100_000, createdAt: TransactionFixtures.referenceDate)

    private func lent(_ amount: Decimal, to item: MoneyOwed, status: TransactionStatus = .confirmed) -> Domain.Transaction {
        TransactionFixtures.make(amount: amount, status: status, kind: .transfer, walletID: wallet.id, moneyOwedID: item.id)
    }

    private func returned(_ amount: Decimal, by item: MoneyOwed, status: TransactionStatus = .confirmed) -> Domain.Transaction {
        TransactionFixtures.make(
            amount: amount, status: status, kind: .transfer, destinationWalletID: wallet.id, moneyOwedID: item.id
        )
    }

    private func overview(
        _ items: FakeMoneyOwedRepository,
        _ rows: FakeTransactionRepository,
        excluding id: UUID? = nil
    ) async throws -> MoneyOwedOverview {
        try await GetMoneyOwed(moneyOwed: items, transactions: rows, calendar: calendar)(excluding: id)
    }

    // MARK: - Remainder

    @Test func lendingRaisesAndReturningLowersTheRemainder() async throws {
        let rows = FakeTransactionRepository([lent(500_000, to: budi), returned(200_000, by: budi)])

        let result = try await overview(FakeMoneyOwedRepository([budi]), rows)

        #expect(result.active.map(\.remainingAmount) == [400_000])
        #expect(result.total == 400_000)
        #expect(result.namesByID == [budi.id: "Budi"])
    }

    @Test func uncountedRowsDoNotChangeTheRemainder() async throws {
        let unread = TransactionFixtures.make(
            amount: 500_000, parseResult: .unrecognized, kind: .transfer, walletID: wallet.id, moneyOwedID: budi.id
        )

        let result = try await overview(FakeMoneyOwedRepository([budi]), FakeTransactionRepository([unread]))

        #expect(result.total == 100_000)
    }

    @Test func excludedTransactionIsLeftOut() async throws {
        let loan = lent(500_000, to: budi)

        let result = try await overview(FakeMoneyOwedRepository([budi]), FakeTransactionRepository([loan]), excluding: loan.id)

        #expect(result.total == 100_000)
    }

    @Test func remainderIsNeverShownBelowZero() async throws {
        let rows = FakeTransactionRepository([returned(150_000, by: budi)])

        let result = try await overview(FakeMoneyOwedRepository([budi]), rows)

        #expect(result.settled.map(\.remainingAmount) == [0])
    }

    @Test func editingSetsWhatIsOwedNow() async throws {
        let items = FakeMoneyOwedRepository([budi])
        let loan = lent(500_000, to: budi)
        let rows = FakeTransactionRepository([loan])
        let update = UpdateMoneyOwed(moneyOwed: items, transactions: rows, calendar: calendar)

        let updated = try await update(id: budi.id, draft: MoneyOwedDraft(name: "Budi", remainingAmount: 50_000, dueDate: nil))

        #expect(updated.remainingAmount == 50_000)
        #expect(try await overview(items, rows).total == 50_000)
        await rows.delete(id: loan.id)
        #expect(try await overview(items, rows).total == 0)
    }

    @Test func receivingCashCountsLinkedLoans() async throws {
        let empty = MoneyOwed(name: "Sari", remainingAmount: 0, createdAt: TransactionFixtures.referenceDate)
        let items = FakeMoneyOwedRepository([empty])
        let rows = FakeTransactionRepository([lent(500_000, to: empty)])
        let receive = RecordMoneyReceived(moneyOwed: items, transactions: rows)

        await #expect(throws: DomainError.invalidAmount) { try await receive(id: empty.id, amount: 500_001) }
        let left = try await receive(id: empty.id, amount: 500_000)

        #expect(left.remainingAmount == 0)
        #expect(try await overview(items, rows).total == 0)
    }

    // MARK: - Transaction rules

    @Test func convertingAwayFromTransferDropsTheLink() {
        let back = returned(200_000, by: budi)

        for kind in [TransactionKind.expense, .income] {
            let converted = back.convertingKind(to: kind)
            #expect(converted.moneyOwedID == nil)
            #expect(converted.walletID == wallet.id)
            #expect(converted.destinationWalletID == nil)
        }
    }

    @Test func aLoanTurnedIntoAnotherKindKeepsItsWallet() {
        let loan = lent(500_000, to: budi)

        for kind in [TransactionKind.expense, .income] {
            let converted = loan.convertingKind(to: kind)
            #expect(converted.walletID == wallet.id)
            #expect(converted.destinationWalletID == nil)
            #expect(converted.moneyOwedID == nil)
        }
    }

    @Test func returnedRowIsNotMissingAWallet() async throws {
        let back = returned(200_000, by: budi, status: .pending)
        let newer = TransactionFixtures.make(date: back.date.addingTimeInterval(60), status: .pending, walletID: wallet.id)

        let queue = try await GetPendingTransactions(transactions: FakeTransactionRepository([back, newer]))()

        #expect(!back.isMissingWallet)
        #expect(queue.map(\.id) == [newer.id, back.id])
    }

    @Test func linkedTransfersStayOutOfSummary() async throws {
        let loan = TransactionFixtures.make(
            amount: 500_000, date: TransactionFixtures.jakarta(2026, 12, 10), status: .confirmed,
            kind: .transfer, walletID: wallet.id, moneyOwedID: budi.id
        )
        let today = TransactionFixtures.jakarta(2026, 12, 29)
        let summary = GetMonthlySummary(
            transactions: FakeTransactionRepository([loan]), categories: FakeCategoryRepository(),
            calendar: calendar, now: { today }
        )

        let result = try await summary(monthContaining: today, kind: .expense)

        #expect(result.expenseTotal == 0)
        #expect(result.incomeTotal == 0)
        #expect(wallet.balance(applying: [loan]) == 500_000)
    }

    // MARK: - Saving

    /// The repositories behind `SaveMoneyOwedTransfer`, holding `items` and `rows`.
    private func store(
        _ items: [MoneyOwed] = [],
        _ rows: [Domain.Transaction] = []
    ) -> (items: FakeMoneyOwedRepository, rows: FakeTransactionRepository, save: SaveMoneyOwedTransfer) {
        let transactions = FakeTransactionRepository(rows)
        let moneyOwed = FakeMoneyOwedRepository(items, transactions: transactions)
        let save = SaveMoneyOwedTransfer(
            transactions: transactions,
            moneyOwed: moneyOwed,
            wallets: FakeWalletRepository([wallet]),
            now: { TransactionFixtures.referenceDate }
        )
        return (moneyOwed, transactions, save)
    }

    @discardableResult
    private func perform(
        _ save: SaveMoneyOwedTransfer,
        id: UUID? = nil,
        amount: Decimal = 500_000,
        note: String? = nil,
        party: MoneyOwedParty,
        direction: MoneyOwedDirection? = nil
    ) async throws -> Domain.Transaction {
        try await save(
            id: id, amount: amount, date: TransactionFixtures.referenceDate, note: note,
            party: party, direction: direction ?? .lent(fromWalletID: wallet.id)
        )
    }

    @Test func lendingToANewPersonCreatesTheItem() async throws {
        let store = store()

        let saved = try await perform(store.save, party: .new(name: "  Sari "))

        let item = try #require(await store.items.all().first)
        #expect(item.name == "Sari")
        #expect(item.remainingAmount == 0)
        #expect(item.dueDate == nil)
        #expect(await store.rows.all() == [saved])
        #expect(saved.moneyOwedID == item.id)
        #expect(saved.kind == .transfer)
        #expect(saved.status == .confirmed)
        #expect(saved.source == .manual)
        #expect(saved.walletID == wallet.id)
        #expect(saved.destinationWalletID == nil)
        #expect(saved.categoryID == nil)
    }

    @Test func blankNameIsRefused() async {
        let store = store()

        await #expect(throws: DomainError.missingName) { try await perform(store.save, party: .new(name: " ")) }

        #expect(await store.rows.all().isEmpty)
        #expect(await store.items.all().isEmpty)
    }

    @Test func linkingAPendingExpenseKeepsItsStatusAndClearsPromo() async throws {
        var pending = TransactionFixtures.make(amount: 500_000, categoryID: UUID(), walletID: wallet.id, categoryGuessed: true)
        pending.possiblePromo = true
        let store = store([budi], [pending])

        let saved = try await perform(store.save, id: pending.id, party: .existing(id: budi.id))

        #expect(saved.status == .pending)
        #expect(saved.source == .notification)
        #expect(saved.rawText == pending.rawText)
        #expect(!saved.possiblePromo)
        #expect(!saved.categoryGuessed)
        #expect(saved.categoryID == nil)
        #expect(await store.rows.all() == [saved])
    }

    @Test func linkingAnIncomeAsReturned() async throws {
        let income = TransactionFixtures.make(amount: 100_000, kind: .income, walletID: wallet.id)
        let store = store([budi], [income])

        let saved = try await perform(
            store.save, id: income.id, amount: 100_000,
            party: .existing(id: budi.id), direction: .returned(toWalletID: wallet.id)
        )

        #expect(saved.walletID == nil)
        #expect(saved.destinationWalletID == wallet.id)
    }

    @Test func returningMoreThanOwedIsRefused() async {
        let store = store([budi])
        let back = MoneyOwedDirection.returned(toWalletID: wallet.id)

        await #expect(throws: DomainError.exceedsMoneyOwed) {
            try await perform(store.save, amount: 100_001, party: .existing(id: budi.id), direction: back)
        }
        await #expect(throws: DomainError.exceedsMoneyOwed) {
            try await perform(store.save, party: .new(name: "Sari"), direction: back)
        }
        #expect(await store.rows.all().isEmpty)
        #expect(await store.items.all() == [budi])
    }

    @Test func resavingDoesNotCountTwice() async throws {
        var due = budi
        due.dueDate = TransactionFixtures.jakarta(2027, 1, 10)
        due.remainingAmount = 0
        let store = store([due])
        let loan = try await perform(store.save, party: .existing(id: due.id))
        await store.items.save(due)

        try await perform(store.save, id: loan.id, party: .existing(id: due.id))

        #expect(try await overview(store.items, store.rows).total == 500_000)
        #expect(await store.items.all().first?.dueDate == due.dueDate)
    }

    @Test func newLoanToASettledPersonClearsTheDate() async throws {
        var settled = budi
        settled.remainingAmount = 0
        settled.dueDate = TransactionFixtures.jakarta(2026, 11, 10)
        var owing = MoneyOwed(name: "Sari", remainingAmount: 1, createdAt: TransactionFixtures.referenceDate)
        owing.dueDate = settled.dueDate
        let store = store([settled, owing])

        try await perform(store.save, party: .existing(id: settled.id))
        try await perform(store.save, party: .existing(id: owing.id))

        #expect(await store.items.moneyOwed(id: settled.id)?.dueDate == nil)
        #expect(await store.items.moneyOwed(id: owing.id)?.dueDate == owing.dueDate)
    }

    @Test func movingALoanAwayFromARepaidPersonIsRefused() async {
        var empty = budi
        empty.remainingAmount = 0
        let loan = lent(500_000, to: empty)
        let store = store([empty], [loan, returned(500_000, by: empty)])

        await #expect(throws: DomainError.moneyOwedBelowZero) {
            try await perform(store.save, id: loan.id, party: .new(name: "Sari"))
        }
        #expect(await store.items.all() == [empty])
    }

    @Test func editingANoteOnADeletedPersonsRowSaves() async throws {
        let loan = lent(500_000, to: budi)
        let store = store([], [loan])

        let saved = try await perform(store.save, id: loan.id, note: "Makan", party: .existing(id: budi.id))

        #expect(saved.note == "Makan")
        #expect(saved.moneyOwedID == budi.id)
        #expect(await store.items.all().isEmpty)
    }

    @Test func aNoteMergedWhileTheFormWasOpenStays() async throws {
        let opened = TransactionFixtures.make(amount: 500_000, walletID: wallet.id)
        var merged = opened
        merged.note = "Warung"
        merged.pairedRawText = "second notification"
        let store = store([budi], [merged])

        let saved = try await store.save(
            id: opened.id, opened: opened, amount: 500_000, date: opened.date, note: nil,
            party: .existing(id: budi.id), direction: .lent(fromWalletID: wallet.id)
        )
        #expect(saved.note == "Warung")

        // The form that showed the merged note may clear it.
        let cleared = try await store.save(
            id: opened.id, opened: saved, amount: 500_000, date: opened.date, note: nil,
            party: .existing(id: budi.id), direction: .lent(fromWalletID: wallet.id)
        )
        #expect(cleared.note == nil)
    }

    @Test func missingWalletOrItemIsRefused() async {
        let store = store([budi])

        await #expect(throws: DomainError.notFound) {
            try await perform(store.save, party: .existing(id: budi.id), direction: .lent(fromWalletID: UUID()))
        }
        await #expect(throws: DomainError.notFound) { try await perform(store.save, party: .existing(id: UUID())) }
        await #expect(throws: DomainError.notFound) {
            try await perform(store.save, id: UUID(), party: .existing(id: budi.id))
        }
        await #expect(throws: DomainError.invalidAmount) {
            try await perform(store.save, amount: 0, party: .existing(id: budi.id))
        }
    }

    // MARK: - Editing and deleting

    /// A person with nothing recorded, a loan and the money back.
    private func repaid(
        returnStatus: TransactionStatus = .confirmed,
        parseResult: ParseResult = .ok
    ) -> (item: MoneyOwed, loan: Domain.Transaction, back: Domain.Transaction) {
        var item = budi
        item.remainingAmount = 0
        var back = returned(500_000, by: item, status: returnStatus)
        back.parseResult = parseResult
        return (item, lent(500_000, to: item), back)
    }

    @Test(arguments: [(TransactionStatus.confirmed, ParseResult.ok), (.pending, .unrecognized)])
    func deletingARepaidLoanIsRefused(status: TransactionStatus, parseResult: ParseResult) async {
        let sample = repaid(returnStatus: status, parseResult: parseResult)
        let rows = FakeTransactionRepository([sample.loan, sample.back])
        let delete = DeleteTransaction(transactions: rows, moneyOwed: FakeMoneyOwedRepository([sample.item]))

        await #expect(throws: DomainError.moneyOwedBelowZero) { try await delete(id: sample.loan.id) }

        #expect(await rows.all() == [sample.loan, sample.back])
    }

    @Test func turningARepaidLoanIntoAnExpenseIsRefused() async {
        let sample = repaid()
        let rows = FakeTransactionRepository([sample.loan, sample.back])
        let update = UpdateTransaction(
            transactions: rows, categories: FakeCategoryRepository(), moneyOwed: FakeMoneyOwedRepository([sample.item])
        )

        await #expect(throws: DomainError.moneyOwedBelowZero) { try await update(sample.loan.convertingKind(to: .expense)) }

        #expect(await rows.all() == [sample.loan, sample.back])
    }

    @Test func deletingTheRepaymentFirstIsAllowed() async throws {
        let sample = repaid()
        let rows = FakeTransactionRepository([sample.loan, sample.back])
        let delete = DeleteTransaction(transactions: rows, moneyOwed: FakeMoneyOwedRepository([sample.item]))

        try await delete(id: sample.back.id)
        try await delete(id: sample.loan.id)

        #expect(await rows.all().isEmpty)
    }

    @Test func deletingARowOfADeletedPersonIsAllowed() async throws {
        let sample = repaid()
        let rows = FakeTransactionRepository([sample.loan, sample.back])

        try await DeleteTransaction(transactions: rows, moneyOwed: FakeMoneyOwedRepository())(id: sample.loan.id)

        #expect(await rows.all() == [sample.back])
    }

    @Test func linkedTransferNeedsExactlyOneWallet() async throws {
        let loan = lent(500_000, to: budi)
        let rows = FakeTransactionRepository([loan])
        let update = UpdateTransaction(
            transactions: rows, categories: FakeCategoryRepository(), moneyOwed: FakeMoneyOwedRepository([budi])
        )
        var edited = loan
        edited.note = "Makan"

        try await update(edited)
        #expect(await rows.all() == [edited])

        var neither = edited
        neither.walletID = nil
        var both = edited
        both.destinationWalletID = UUID()
        for broken in [neither, both] {
            await #expect(throws: DomainError.missingWallet) { try await update(broken) }
        }
        var categorized = edited
        categorized.categoryID = UUID()
        await #expect(throws: DomainError.categoryKindMismatch) { try await update(categorized) }
    }
}

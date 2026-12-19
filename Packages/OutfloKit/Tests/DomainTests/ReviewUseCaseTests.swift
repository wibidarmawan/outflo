//
//  ReviewUseCaseTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct ReviewUseCaseTests {
    private typealias Fixtures = TransactionFixtures

    @Test func pendingOrderPutsUnrecognizedFirst() async throws {
        let older = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-100))
        let newer = Fixtures.make(date: Fixtures.referenceDate)
        let duplicate = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-200), possibleDuplicate: true)
        let unrecognized = Fixtures.make(amount: nil, date: Fixtures.referenceDate.addingTimeInterval(-300), parseResult: .unrecognized)
        let confirmed = Fixtures.make(status: .confirmed)
        let repository = FakeTransactionRepository([older, newer, duplicate, unrecognized, confirmed])

        let pending = try await GetPendingTransactions(transactions: repository)()

        #expect(pending.map(\.id) == [unrecognized.id, duplicate.id, newer.id, older.id])
        #expect(try await GetPendingCount(transactions: repository)() == 4)
    }

    @Test func confirmRejectsMissingAmount() async throws {
        let unrecognized = Fixtures.make(amount: nil, parseResult: .unrecognized)
        let repository = FakeTransactionRepository([unrecognized])

        await #expect(throws: DomainError.missingAmount) {
            try await ConfirmTransaction(transactions: repository)(id: unrecognized.id)
        }
        await #expect(throws: DomainError.notFound) {
            try await ConfirmTransaction(transactions: repository)(id: UUID())
        }
        #expect(await repository.transaction(id: unrecognized.id)?.status == .pending)
    }

    @Test func confirmAllSkipsUnrecognizedWithoutAmount() async throws {
        let withAmounts = (0..<3).map { _ in Fixtures.make() }
        let unrecognized = Fixtures.make(amount: nil, parseResult: .unrecognized)
        let repository = FakeTransactionRepository(withAmounts + [unrecognized])

        let confirmedCount = try await ConfirmAllPendingTransactions(transactions: repository)()

        #expect(confirmedCount == 3)
        let stillPending = try await GetPendingTransactions(transactions: repository)()
        #expect(stillPending.map(\.id) == [unrecognized.id])
    }

    @Test func confirmRulesOnTransaction() {
        #expect(Fixtures.make().canBeConfirmedInBulk)
        #expect(!Fixtures.make(amount: nil, parseResult: .unrecognized).canBeConfirmed)
        #expect(Fixtures.make(parseResult: .unrecognized).canBeConfirmed)
        #expect(!Fixtures.make(parseResult: .unrecognized).canBeConfirmedInBulk)
        #expect(!Fixtures.make(status: .confirmed).canBeConfirmedInBulk)
    }

    @Test func confirmAllWritesOnce() async throws {
        let repository = FakeTransactionRepository((0..<3).map { _ in Fixtures.make() })

        _ = try await ConfirmAllPendingTransactions(transactions: repository)()

        #expect(await repository.saveCount == 0)
        #expect(await repository.saveAllCount == 1)
    }

    @Test func updateKeepsConfirmedStatus() async throws {
        let confirmed = Fixtures.make(status: .confirmed)
        let repository = FakeTransactionRepository([confirmed])
        var edited = confirmed
        edited.amount = 25_000
        edited.status = .pending

        try await UpdateTransaction(transactions: repository)(edited)

        let saved = try #require(await repository.transaction(id: confirmed.id))
        #expect(saved.amount == 25_000)
        #expect(saved.status == .confirmed)
    }

    @Test func manualTransactionIsConfirmed() async throws {
        let repository = FakeTransactionRepository()
        let categoryID = UUID()
        let addManual = AddManualTransaction(transactions: repository, now: { Fixtures.referenceDate })

        let transaction = try await addManual(amount: 15_000, categoryID: categoryID, note: "Warung", date: Fixtures.referenceDate)

        #expect(transaction.status == .confirmed)
        #expect(transaction.source == .manual)
        #expect(transaction.parseResult == .ok)
        #expect(transaction.categoryID == categoryID)
        #expect(transaction.rawText == nil)
        #expect(await repository.all() == [transaction])
    }

    @Test func manualRejectsZeroAmount() async throws {
        let repository = FakeTransactionRepository()
        let addManual = AddManualTransaction(transactions: repository, now: { Fixtures.referenceDate })

        await #expect(throws: DomainError.invalidAmount) {
            try await addManual(amount: 0, categoryID: UUID(), note: nil, date: Fixtures.referenceDate)
        }
        #expect(await repository.all().isEmpty)
    }

    @Test func transactionsForMonthOnly() async throws {
        let lastOfNovember = Fixtures.make(date: Fixtures.jakarta(2026, 11, 30, 23, 59))
        let earlyDecember = Fixtures.make(date: Fixtures.jakarta(2026, 12, 1, 0, 1))
        let lateDecember = Fixtures.make(date: Fixtures.jakarta(2026, 12, 31, 23, 59))
        let january = Fixtures.make(date: Fixtures.jakarta(2027, 1, 1, 0, 1))
        let repository = FakeTransactionRepository([lastOfNovember, earlyDecember, lateDecember, january])
        let getTransactions = GetTransactions(transactions: repository, calendar: Fixtures.jakartaCalendar)

        let december = try await getTransactions(monthContaining: Fixtures.jakarta(2026, 12, 18))

        #expect(december.map(\.id) == [lateDecember.id, earlyDecember.id])
    }
}

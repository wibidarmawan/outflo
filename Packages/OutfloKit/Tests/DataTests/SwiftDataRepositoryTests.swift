//
//  SwiftDataRepositoryTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import Testing

@Suite struct SwiftDataRepositoryTests {
    private static let referenceDate = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeRepositories() throws -> (SwiftDataTransactionRepository, SwiftDataCategoryRepository) {
        let container = try OutfloStore.makeContainer(inMemory: true)
        return (SwiftDataTransactionRepository(modelContainer: container), SwiftDataCategoryRepository(modelContainer: container))
    }

    private func transaction(amount: Decimal? = 10_000, date: Date = referenceDate) -> Transaction {
        Transaction(
            amount: amount,
            date: date,
            categoryID: UUID(),
            note: "Indomaret",
            status: .pending,
            source: .notification,
            parseResult: amount == nil ? .unrecognized : .ok,
            rawText: "You spent IDR 10,000.00 at Groceries.",
            possibleDuplicate: true,
            createdAt: Self.referenceDate.addingTimeInterval(3)
        )
    }

    @Test func saveAndLoadRoundTrip() async throws {
        let (transactions, _) = try makeRepositories()
        let withAmount = transaction(amount: Decimal(string: "7500.5"))
        var withoutAmount = transaction(amount: nil)
        withoutAmount.categoryID = nil
        withoutAmount.note = nil

        try await transactions.save(withAmount)
        try await transactions.save(withoutAmount)

        #expect(try await transactions.transaction(id: withAmount.id) == withAmount)
        #expect(try await transactions.transaction(id: withoutAmount.id) == withoutAmount)
    }

    @Test func saveUpdatesExistingByID() async throws {
        let (transactions, _) = try makeRepositories()
        var original = transaction()
        try await transactions.save(original)
        original.amount = 99_000
        original.status = .confirmed

        try await transactions.save(original)

        #expect(try await transactions.all() == [original])
    }

    @Test func rangeQueryIsHalfOpen() async throws {
        let (transactions, _) = try makeRepositories()
        let start = Self.referenceDate
        let end = start.addingTimeInterval(3_600)
        let atStart = transaction(date: start)
        let inside = transaction(date: start.addingTimeInterval(60))
        let atEnd = transaction(date: end)
        for item in [atStart, inside, atEnd] {
            try await transactions.save(item)
        }

        let found = try await transactions.transactions(from: start, to: end)

        #expect(Set(found.map(\.id)) == [atStart.id, inside.id])
    }

    @Test func deleteRemoves() async throws {
        let (transactions, _) = try makeRepositories()
        let kept = transaction()
        let removed = transaction()
        try await transactions.save(kept)
        try await transactions.save(removed)

        try await transactions.delete(id: removed.id)

        #expect(try await transactions.all() == [kept])
    }

    @Test func saveAllInsertsAndUpdates() async throws {
        let (transactions, _) = try makeRepositories()
        var existing = transaction()
        try await transactions.save(existing)
        existing.status = .confirmed
        let added = transaction(amount: 20_000)

        try await transactions.saveAll([existing, added])

        #expect(try await transactions.transaction(id: existing.id)?.status == .confirmed)
        #expect(try await transactions.transaction(id: added.id) == added)
        #expect(try await transactions.all().count == 2)
    }

    @Test func uncategorizeClearsOnlyThatCategory() async throws {
        let (transactions, _) = try makeRepositories()
        let categoryID = UUID()
        var inCategory = transaction()
        inCategory.categoryID = categoryID
        let elsewhere = transaction()
        try await transactions.save(inCategory)
        try await transactions.save(elsewhere)

        try await transactions.uncategorize(categoryID: categoryID)

        #expect(try await transactions.transaction(id: inCategory.id)?.categoryID == nil)
        #expect(try await transactions.transaction(id: elsewhere.id)?.categoryID == elsewhere.categoryID)
    }

    @Test func categoryDeleteRemoves() async throws {
        let (_, categories) = try makeRepositories()
        let hobby = Domain.Category(name: "Hobby", origin: .user, colorKey: .pink, symbolName: "tag.fill")
        try await categories.save(hobby)

        try await categories.delete(id: hobby.id)

        #expect(try await categories.all().isEmpty)
    }

    @Test func concurrentIntakeStoresBoth() async throws {
        let (transactions, categories) = try makeRepositories()
        let intake = LogTransactionFromNotification(
            transactions: transactions,
            categories: categories,
            intakeStatus: InMemoryIntakeStatusRepository(),
            parser: BCANotificationParser(),
            now: { Self.referenceDate }
        )
        let first = IncomingNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 31,000.00 at Food & Beverage.",
            date: Self.referenceDate
        )
        let second = IncomingNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR 50,000.00 at Transportation.",
            date: Self.referenceDate.addingTimeInterval(1)
        )

        async let firstResult = intake(first)
        async let secondResult = intake(second)
        _ = try await (firstResult, secondResult)

        #expect(try await transactions.all().count == 2)
        #expect(try await categories.all().count == 2)
    }
}

/// Intake status kept in memory, for tests that do not exercise UserDefaults.
private actor InMemoryIntakeStatusRepository: IntakeStatusRepository {
    private var current = IntakeStatus()

    func status() -> IntakeStatus { current }

    func recordReceived(at date: Date, ignored: Bool) {
        current.lastReceivedAt = date
        if ignored {
            current.ignoredCount += 1
        }
    }
}

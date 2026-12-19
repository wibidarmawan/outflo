//
//  LogTransactionFromNotificationTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct LogTransactionFromNotificationTests {
    private static let fixedNow = Date(timeIntervalSince1970: 1_800_000_000)
    private let transactions = FakeTransactionRepository()
    private let categories = FakeCategoryRepository()
    private let intakeStatus = FakeIntakeStatusRepository()

    private let foodBody = "You spent IDR 31,000.00 at Food & Beverage."

    private func makeUseCase(_ parser: FakeParser) -> LogTransactionFromNotification {
        LogTransactionFromNotification(
            transactions: transactions,
            categories: categories,
            intakeStatus: intakeStatus,
            parser: parser,
            now: { Self.fixedNow }
        )
    }

    private func financialDiary(_ body: String, at date: Date) -> IncomingNotification {
        IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date)
    }

    private func stored(_ result: IntakeResult) throws -> Transaction {
        guard case .stored(let transaction) = result else {
            Issue.record("Expected .stored, got \(result)")
            throw DomainError.notFound
        }
        return transaction
    }

    private var foodParser: FakeParser {
        FakeParser(outcomes: [foodBody: .transaction(amount: 31_000, categoryName: "Food & Beverage")])
    }

    @Test func storesRecognizedTransaction() async throws {
        let date = Self.fixedNow.addingTimeInterval(-5)
        let transaction = try stored(try await makeUseCase(foodParser)(financialDiary(foodBody, at: date)))

        #expect(transaction.amount == 31_000)
        #expect(transaction.status == .pending)
        #expect(transaction.parseResult == .ok)
        #expect(transaction.source == .notification)
        #expect(transaction.rawText == foodBody)
        #expect(transaction.date == date)
        #expect(transaction.createdAt == Self.fixedNow)

        let category = try #require(await categories.all().first { $0.name == "Food & Beverage" })
        #expect(category.colorKey == .orange)
        #expect(category.origin == .bca)
        #expect(transaction.categoryID == category.id)
        #expect(await transactions.all() == [transaction])
    }

    @Test func storesUnrecognizedWithTransactionTitle() async throws {
        let body = "Kamu belanja sesuatu yang aneh"
        let transaction = try stored(try await makeUseCase(FakeParser())(financialDiary(body, at: Self.fixedNow)))

        #expect(transaction.amount == nil)
        #expect(transaction.parseResult == .unrecognized)
        #expect(transaction.status == .pending)
        #expect(transaction.categoryID == nil)
    }

    @Test func storesOtherTitleWithAmountAsUnrecognized() async throws {
        let body = "Anda belanja Rp 50.000 di Indomaret"
        let parser = FakeParser(bodiesWithAmount: [body])
        let notification = IncomingNotification(title: "Catatan Keuangan", body: body, date: Self.fixedNow)
        let transaction = try stored(try await makeUseCase(parser)(notification))

        #expect(transaction.parseResult == .unrecognized)
        #expect(transaction.amount == nil)
        #expect(transaction.rawText == body)
    }

    @Test func ignoresNonTransactionWithoutStoringText() async throws {
        let notification = IncomingNotification(title: "Promo", body: "Your OTP is 123456", date: Self.fixedNow)
        let result = try await makeUseCase(FakeParser())(notification)

        #expect(result == .ignoredNonTransaction)
        #expect(await transactions.all().isEmpty)
        #expect(await intakeStatus.status().ignoredCount == 1)
    }

    @Test func exactDuplicateIsIgnored() async throws {
        let useCase = makeUseCase(foodParser)
        let notification = financialDiary(foodBody, at: Self.fixedNow)
        _ = try await useCase(notification)
        let second = try await useCase(notification)

        #expect(second == .ignoredDuplicate)
        #expect(await transactions.all().count == 1)
    }

    @Test func nearDuplicateIsFlagged() async throws {
        let useCase = makeUseCase(foodParser)
        _ = try await useCase(financialDiary(foodBody, at: Self.fixedNow))
        let second = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow.addingTimeInterval(30))))

        #expect(second.possibleDuplicate)
        #expect(await transactions.all().count == 2)
    }

    @Test func sameTextOutsideWindowIsNormal() async throws {
        let useCase = makeUseCase(foodParser)
        _ = try await useCase(financialDiary(foodBody, at: Self.fixedNow))
        let second = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow.addingTimeInterval(61))))

        #expect(second.possibleDuplicate == false)
    }

    @Test func duplicateCheckIgnoresSurroundingWhitespace() async throws {
        let useCase = makeUseCase(foodParser)
        _ = try await useCase(financialDiary(foodBody, at: Self.fixedNow))
        let second = try await useCase(financialDiary("  \(foodBody)\n", at: Self.fixedNow))

        #expect(second == .ignoredDuplicate)
        #expect(await transactions.all().count == 1)
    }

    @Test func existingCategoryMatchesIgnoringCase() async throws {
        let existing = Domain.Category(name: "food & beverage", origin: .user, colorKey: .pink, symbolName: CategoryCatalog.defaultSymbolName)
        await categories.save(existing)

        let transaction = try stored(try await makeUseCase(foodParser)(financialDiary(foodBody, at: Self.fixedNow)))

        #expect(transaction.categoryID == existing.id)
        #expect(await categories.all().count == 1)
    }

    @Test func concurrentDoubleTriggerStoresOnce() async throws {
        let useCase = makeUseCase(foodParser)
        let notification = financialDiary(foodBody, at: Self.fixedNow)

        async let first = useCase(notification)
        async let second = useCase(notification)
        let results = try await [first, second]

        #expect(await transactions.all().count == 1)
        #expect(results.contains(.ignoredDuplicate))
    }

    @Test func concurrentNewCategoryIsCreatedOnce() async throws {
        let otherBody = "You spent IDR 45,000.00 at Food & Beverage."
        var parser = foodParser
        parser.outcomes[otherBody] = .transaction(amount: 45_000, categoryName: "Food & Beverage")
        let useCase = makeUseCase(parser)

        async let first = useCase(financialDiary(foodBody, at: Self.fixedNow))
        async let second = useCase(financialDiary(otherBody, at: Self.fixedNow.addingTimeInterval(1)))
        _ = try await (first, second)

        #expect(await categories.all().count == 1)
        #expect(await transactions.all().count == 2)
    }

    @Test func everyCallUpdatesLastReceived() async throws {
        let notification = IncomingNotification(title: "Promo", body: "Diskon 50%", date: Self.fixedNow.addingTimeInterval(-600))
        _ = try await makeUseCase(FakeParser())(notification)

        #expect(await intakeStatus.status().lastReceivedAt == Self.fixedNow)
    }
}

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
    private let categoryRules = FakeCategoryRuleRepository()
    private let wallets = FakeWalletRepository()
    private let intakeStatus = FakeIntakeStatusRepository()

    private let foodBody = "You spent IDR 31,000.00 at Food & Beverage."

    private func makeUseCase(
        _ parser: FakeParser,
        transactions: (any TransactionRepository)? = nil,
        categories: (any CategoryRepository)? = nil,
        categoryRules: (any CategoryRuleRepository)? = nil,
        wallets: (any WalletRepository)? = nil
    ) -> LogTransactionFromNotification {
        LogTransactionFromNotification(
            transactions: transactions ?? self.transactions,
            categories: categories ?? self.categories,
            categoryRules: categoryRules ?? self.categoryRules,
            wallets: wallets ?? self.wallets,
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
        FakeParser(outcomes: [foodBody: .transaction(kind: .expense, amount: 31_000, label: "Food & Beverage")])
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
        parser.outcomes[otherBody] = .transaction(kind: .expense, amount: 45_000, label: "Food & Beverage")
        let useCase = makeUseCase(parser)

        async let first = useCase(financialDiary(foodBody, at: Self.fixedNow))
        async let second = useCase(financialDiary(otherBody, at: Self.fixedNow.addingTimeInterval(1)))
        _ = try await (first, second)

        #expect(await categories.all().count == 1)
        #expect(await transactions.all().count == 2)
    }

    // MARK: - Income and wallets

    private let incomeBody = "You received IDR 11,000,000.00 from **PAY **BIT."

    private func bcaWallet() -> Wallet {
        Wallet(name: "BCA", type: .bank, colorKey: .blue, symbolName: "building.columns", openingBalance: 0,
               balanceStartDate: Self.fixedNow, sourceAppNames: [IntakeRules.bcaAppName])
    }

    private func goPayWallet() -> Wallet {
        Wallet(name: "GoPay", type: .ewallet, colorKey: .green, symbolName: "iphone", openingBalance: 0,
               balanceStartDate: Self.fixedNow, sourceAppNames: ["GoPay"])
    }

    private var incomeParser: FakeParser {
        FakeParser(outcomes: [incomeBody: .transaction(kind: .income, amount: 11_000_000, label: "**PAY **BIT")])
    }

    @Test func storesIncomeWithSenderLabel() async throws {
        let transaction = try stored(try await makeUseCase(incomeParser)(financialDiary(incomeBody, at: Self.fixedNow)))

        #expect(transaction.kind == .income)
        #expect(transaction.amount == 11_000_000)
        #expect(transaction.label == "**PAY **BIT")
        #expect(transaction.parseResult == .ok)
    }

    @Test func incomeBeforePresetsGetsNoCategory() async throws {
        let existing = Domain.Category(name: "Groceries", origin: .user, colorKey: .pink, symbolName: CategoryCatalog.defaultSymbolName)
        await categories.save(existing)
        let before = await categories.all()

        let transaction = try stored(try await makeUseCase(incomeParser)(financialDiary(incomeBody, at: Self.fixedNow)))

        #expect(transaction.categoryID == nil)
        #expect(await categories.all() == before)
    }

    @Test func spendingKeepsMyBCACategoryAsLabel() async throws {
        let transaction = try stored(try await makeUseCase(foodParser)(financialDiary(foodBody, at: Self.fixedNow)))

        #expect(transaction.kind == .expense)
        #expect(transaction.label == "Food & Beverage")
    }

    @Test func financialDiaryGoesToBCAWallet() async throws {
        let bca = bcaWallet()
        await wallets.save(bca)
        await wallets.save(goPayWallet())
        let unrecognizedBody = "Kamu belanja sesuatu yang aneh"
        var parser = incomeParser
        parser.outcomes[foodBody] = .transaction(kind: .expense, amount: 31_000, label: "Food & Beverage")
        parser.bodiesWithAmount = ["Anda belanja Rp 50.000"]
        let useCase = makeUseCase(parser)

        let spending = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow)))
        let income = try stored(try await useCase(financialDiary(incomeBody, at: Self.fixedNow.addingTimeInterval(1))))
        let unrecognized = try stored(try await useCase(financialDiary(unrecognizedBody, at: Self.fixedNow.addingTimeInterval(2))))
        let otherTitle = IncomingNotification(title: "Catatan Keuangan", body: "Anda belanja Rp 50.000", date: Self.fixedNow.addingTimeInterval(3))
        let other = try stored(try await useCase(otherTitle))

        #expect(spending.walletID == bca.id)
        #expect(income.walletID == bca.id)
        #expect(unrecognized.walletID == bca.id)
        #expect(other.walletID == nil)
    }

    @Test func noBCAWalletLeavesWalletEmpty() async throws {
        await wallets.save(goPayWallet())
        let transaction = try stored(try await makeUseCase(foodParser)(financialDiary(foodBody, at: Self.fixedNow)))

        #expect(transaction.walletID == nil)
    }

    @Test func failedWalletLookupStillStoresTheNotification() async throws {
        let useCase = makeUseCase(foodParser, wallets: FailingWalletRepository())

        let transaction = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow)))

        #expect(transaction.walletID == nil)
        #expect(transaction.amount == 31_000)
        #expect(await transactions.all() == [transaction])
    }

    @Test func failedDuplicateLookupStillStoresFlagged() async throws {
        let useCase = makeUseCase(foodParser, transactions: RangeFailingTransactionRepository(base: transactions))

        let result = try await useCase(financialDiary(foodBody, at: Self.fixedNow))

        let transaction = try stored(result)
        #expect(transaction.possibleDuplicate)
        #expect(transaction.amount == 31_000)
        #expect(await transactions.all() == [transaction])
    }

    @Test func failedCategoryLookupStoresUncategorized() async throws {
        let useCase = makeUseCase(foodParser, categories: FailingCategoryRepository())

        let transaction = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow)))

        #expect(transaction.categoryID == nil)
        #expect(transaction.kind == .expense)
        #expect(transaction.amount == 31_000)
        #expect(transaction.label == "Food & Beverage")
        #expect(transaction.parseResult == .ok)
        #expect(await transactions.all() == [transaction])
    }

    @Test func failedCategorySaveStoresUncategorized() async throws {
        let useCase = makeUseCase(foodParser, categories: FailingCategoryRepository(failsReads: false))

        let transaction = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow)))

        #expect(transaction.categoryID == nil)
        #expect(transaction.parseResult == .ok)
        #expect(await transactions.all() == [transaction])
    }

    @Test func unrecognizedHasNoKind() async throws {
        let transaction = try stored(try await makeUseCase(FakeParser())(financialDiary("aneh", at: Self.fixedNow)))

        #expect(transaction.kind == nil)
        #expect(transaction.amount == nil)
        #expect(transaction.label == nil)
    }

    @Test func spendingMatchesOnlyExpenseCategories() async throws {
        let incomeCategory = Domain.Category(
            name: "Groceries", origin: .user, colorKey: .pink, symbolName: CategoryCatalog.defaultSymbolName, kind: .income
        )
        await categories.save(incomeCategory)
        let body = "You spent IDR 10,900.00 at Groceries."
        let parser = FakeParser(outcomes: [body: .transaction(kind: .expense, amount: 10_900, label: "Groceries")])

        let transaction = try stored(try await makeUseCase(parser)(financialDiary(body, at: Self.fixedNow)))

        let created = try #require(await categories.all().first { $0.id != incomeCategory.id })
        #expect(created.name == "Groceries")
        #expect(created.kind == .expense)
        #expect(transaction.categoryID == created.id)
    }

    @Test func everyCallUpdatesLastReceived() async throws {
        let notification = IncomingNotification(title: "Promo", body: "Diskon 50%", date: Self.fixedNow.addingTimeInterval(-600))
        _ = try await makeUseCase(FakeParser())(notification)

        #expect(await intakeStatus.status().lastReceivedAt == Self.fixedNow)
    }

    // MARK: - Preset resolution

    @Test func spendingAfterPresetsCreatesNoCategory() async throws {
        let presets = TransactionFixtures.presetCategories(CategoryPresets.defaultSelection)
        let food = try #require(presets.first { $0.kind == .expense && $0.presetKey == "food" })
        let categories = FakeCategoryRepository(presets)

        let transaction = try stored(
            try await makeUseCase(foodParser, categories: categories)(financialDiary(foodBody, at: Self.fixedNow))
        )

        #expect(transaction.categoryID == food.id)
        #expect(transaction.categoryGuessed == false)
        #expect(await categories.all().count == presets.count)
    }

    @Test func incomeAfterPresetsGoesToOtherGuessed() async throws {
        let presets = TransactionFixtures.presetCategories(CategoryPresets.defaultSelection)
        let incomeOther = try #require(presets.first { $0.kind == .income && $0.isOther })
        let categories = FakeCategoryRepository(presets)

        let transaction = try stored(
            try await makeUseCase(incomeParser, categories: categories)(financialDiary(incomeBody, at: Self.fixedNow))
        )

        #expect(transaction.categoryID == incomeOther.id)
        #expect(transaction.categoryGuessed == true)
        #expect(await categories.all().count == presets.count)
    }

    @Test func intakeBeforePresetsUsesLegacyCategories() async throws {
        var parser = foodParser
        parser.outcomes[incomeBody] = .transaction(kind: .income, amount: 11_000_000, label: "**PAY **BIT")
        let useCase = makeUseCase(parser)

        let spending = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow)))
        let income = try stored(try await useCase(financialDiary(incomeBody, at: Self.fixedNow.addingTimeInterval(1))))

        let created = try #require(await categories.all().first)
        #expect(await categories.all().count == 1)
        #expect(created.origin == .bca)
        #expect(created.name == "Food & Beverage")
        #expect(spending.categoryID == created.id)
        #expect(income.categoryID == nil)
    }

    @Test func failedRuleLookupStoresUncategorized() async throws {
        let presets = TransactionFixtures.presetCategories(CategoryPresets.defaultSelection)
        let categories = FakeCategoryRepository(presets)
        let useCase = makeUseCase(
            foodParser,
            categories: categories,
            categoryRules: FailingCategoryRuleRepository()
        )

        let transaction = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow)))

        #expect(transaction.categoryID == nil)
        #expect(transaction.parseResult == .ok)
        #expect(await transactions.all() == [transaction])
    }
}

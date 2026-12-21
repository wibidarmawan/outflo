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
        genericReader: FakeGenericReader = FakeGenericReader(),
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
            bankParsers: [parser],
            genericReader: genericReader,
            now: { Self.fixedNow }
        )
    }

    private func financialDiary(_ body: String, at date: Date, appName: String? = nil) -> IncomingNotification {
        IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date, appName: appName)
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
        let reader = FakeGenericReader(amountTexts: [body])
        let notification = IncomingNotification(title: "Catatan Keuangan", body: body, date: Self.fixedNow)
        let transaction = try stored(try await makeUseCase(FakeParser(), genericReader: reader)(notification))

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
        let otherBody = "Anda belanja Rp 50.000"
        var parser = incomeParser
        parser.outcomes[foodBody] = .transaction(kind: .expense, amount: 31_000, label: "Food & Beverage")
        let reader = FakeGenericReader(amountTexts: [otherBody])
        let useCase = makeUseCase(parser, genericReader: reader)

        let spending = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow)))
        let income = try stored(try await useCase(financialDiary(incomeBody, at: Self.fixedNow.addingTimeInterval(1))))
        let unrecognized = try stored(try await useCase(financialDiary(unrecognizedBody, at: Self.fixedNow.addingTimeInterval(2))))
        let otherTitle = IncomingNotification(title: "Catatan Keuangan", body: otherBody, date: Self.fixedNow.addingTimeInterval(3))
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

    // MARK: - Multi-app intake and generic reading

    @Test func appNameChoosesWallet() async throws {
        let bca = bcaWallet()
        let gopay = goPayWallet()
        await wallets.save(bca)
        await wallets.save(gopay)

        let body = "Pembayaran Rp20.000 ke Toko A"
        let reader = FakeGenericReader(
            suggestions: [body: NotificationSuggestion(amount: 20_000, kind: .expense, label: "Toko A")],
            amountTexts: [body]
        )
        let notification = IncomingNotification(title: "GoPay", body: body, date: Self.fixedNow, appName: "GoPay")

        let transaction = try stored(try await makeUseCase(FakeParser(), genericReader: reader)(notification))

        #expect(transaction.walletID == gopay.id)
        #expect(transaction.amount == 20_000)
        #expect(transaction.kind == .expense)
        #expect(transaction.label == "Toko A")
        #expect(transaction.parseResult == .unrecognized)
        #expect(transaction.status == .pending)
    }

    @Test func appNameMatchesIgnoringCaseAndSpaces() async throws {
        let bca = bcaWallet()
        await wallets.save(bca)

        let notification = IncomingNotification(title: IntakeRules.transactionTitle, body: foodBody, date: Self.fixedNow, appName: " MyBCA ")

        let transaction = try stored(try await makeUseCase(foodParser)(notification))

        #expect(transaction.walletID == bca.id)
    }

    @Test func missingAppNameFallsBackToBankTitle() async throws {
        let bca = bcaWallet()
        await wallets.save(bca)
        let useCase = makeUseCase(foodParser)

        let withNil = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow, appName: nil)))
        let withBlank = try stored(try await useCase(financialDiary(foodBody, at: Self.fixedNow.addingTimeInterval(120), appName: "")))

        #expect(withNil.walletID == bca.id)
        #expect(withBlank.walletID == bca.id)
    }

    @Test func unknownAppLeavesWalletEmpty() async throws {
        await wallets.save(bcaWallet())
        await wallets.save(goPayWallet())
        let body = "Debit Rp 75.000 di Kopi Kenangan"
        let reader = FakeGenericReader(
            suggestions: [body: NotificationSuggestion(amount: 75_000, kind: .expense, label: "Kopi Kenangan")],
            amountTexts: [body]
        )
        let notification = IncomingNotification(title: "Jenius", body: body, date: Self.fixedNow, appName: "Jenius")

        let transaction = try stored(try await makeUseCase(FakeParser(), genericReader: reader)(notification))

        #expect(transaction.walletID == nil)
        #expect(await transactions.all() == [transaction])
    }

    @Test func genericResultIsStoredButNotCounted() async throws {
        await wallets.save(goPayWallet())
        let body = "Pembayaran Rp20.000 ke Toko A"
        let reader = FakeGenericReader(
            suggestions: [body: NotificationSuggestion(amount: 20_000, kind: .expense, label: "Toko A")],
            amountTexts: [body]
        )
        let notification = IncomingNotification(title: "GoPay", body: body, date: Self.fixedNow, appName: "GoPay")

        let transaction = try stored(try await makeUseCase(FakeParser(), genericReader: reader)(notification))

        #expect(transaction.isCounted == false)
    }

    @Test func promoIsStoredAndFlagged() async throws {
        let body = "Promo cashback hingga Rp 50.000"
        let reader = FakeGenericReader(
            suggestions: [body: NotificationSuggestion(amount: 50_000, kind: .income, possiblePromo: true)],
            amountTexts: [body]
        )
        let notification = IncomingNotification(title: "GoPay", body: body, date: Self.fixedNow, appName: "GoPay")

        let transaction = try stored(try await makeUseCase(FakeParser(), genericReader: reader)(notification))

        #expect(transaction.possiblePromo == true)
        #expect(await transactions.all() == [transaction])
    }

    @Test func textWithoutAmountFromOtherAppIsIgnored() async throws {
        let notification = IncomingNotification(title: "GoPay", body: "Kode OTP 123456", date: Self.fixedNow, appName: "GoPay")

        let result = try await makeUseCase(FakeParser())(notification)

        #expect(result == .ignoredNonTransaction)
        #expect(await intakeStatus.status().ignoredCount == 1)
    }

    @Test func unparsedFinancialDiaryUsesGenericReader() async throws {
        let bca = bcaWallet()
        await wallets.save(bca)
        let body = "Transfer masuk Rp 150.000 dari Budi"
        let reader = FakeGenericReader(
            suggestions: [body: NotificationSuggestion(amount: 150_000, kind: .income, label: "Budi")],
            amountTexts: [body]
        )

        let transaction = try stored(try await makeUseCase(FakeParser(), genericReader: reader)(financialDiary(body, at: Self.fixedNow)))

        #expect(transaction.walletID == bca.id)
        #expect(transaction.parseResult == .unrecognized)
        #expect(transaction.amount == 150_000)
        #expect(transaction.kind == .income)
        #expect(transaction.label == "Budi")
    }

    @Test func incomeCategoryTailMapsToIncomingTransfer() async throws {
        let presets = TransactionFixtures.presetCategories(CategoryPresets.defaultSelection)
        let incomingTransfer = try #require(presets.first { $0.kind == .income && $0.presetKey == "incomingTransfer" })
        let categories = FakeCategoryRepository(presets)
        let body = "You received IDR 50.00 from CHRI***NE ANAS**SY in Account Transfer."
        let parser = FakeParser(outcomes: [
            body: .transaction(kind: .income, amount: 50, label: "CHRI***NE ANAS**SY", sourceCategory: "Account Transfer"),
        ])

        let transaction = try stored(
            try await makeUseCase(parser, categories: categories)(financialDiary(body, at: Self.fixedNow))
        )

        #expect(transaction.categoryID == incomingTransfer.id)
        #expect(transaction.categoryGuessed == false)
        #expect(transaction.label == "CHRI***NE ANAS**SY")
    }

    @Test func mergedCounterpartTextIsDuplicate() async throws {
        let body = "Pembayaran Rp 50.000 ke GoPay"
        let existing = Transaction(
            amount: 50_000,
            date: Self.fixedNow,
            status: .confirmed,
            source: .notification,
            parseResult: .ok,
            rawText: "You spent IDR 50,000.00 at Account Transfer.",
            createdAt: Self.fixedNow,
            kind: .transfer,
            counterpartRawText: body
        )
        await transactions.save(existing)
        let reader = FakeGenericReader(amountTexts: [body])
        let useCase = makeUseCase(FakeParser(), genericReader: reader)

        let near = try stored(
            try await useCase(IncomingNotification(title: "GoPay", body: body, date: Self.fixedNow.addingTimeInterval(30), appName: "GoPay"))
        )
        let exact = try await useCase(IncomingNotification(title: "GoPay", body: body, date: Self.fixedNow, appName: "GoPay"))

        #expect(near.possibleDuplicate == true)
        #expect(exact == .ignoredDuplicate)
    }

    /// A merged transfer is dated like its outgoing side, so the incoming text can return up to the match window later.
    @Test func mergedCounterpartTextIsDuplicateAcrossTheMatchWindow() async throws {
        let body = "Dana masuk Rp100.000 dari BCA"
        let transfer = Transaction(
            amount: 100_000,
            date: Self.fixedNow,
            status: .confirmed,
            source: .notification,
            parseResult: .ok,
            rawText: "You spent IDR 101,000.00 at Account Transfer.",
            createdAt: Self.fixedNow,
            kind: .transfer,
            counterpartRawText: body
        )
        await transactions.save(transfer)
        let reader = FakeGenericReader(amountTexts: [body])
        let useCase = makeUseCase(FakeParser(), genericReader: reader)
        let edge = IntakeRules.duplicateWindow + TransferRules.matchWindow

        let outside = try stored(
            try await useCase(IncomingNotification(title: "GoPay", body: body, date: Self.fixedNow.addingTimeInterval(edge + 1), appName: "GoPay"))
        )
        let atEdge = try stored(
            try await useCase(IncomingNotification(title: "GoPay", body: body, date: Self.fixedNow.addingTimeInterval(-edge), appName: "GoPay"))
        )

        #expect(outside.possibleDuplicate == false)
        #expect(atEdge.possibleDuplicate == true)
    }

    /// Only a merged transfer's counterpart text gets the longer window; the same text in `rawText` keeps the duplicate window.
    @Test func rawTextKeepsTheDuplicateWindow() async throws {
        let body = "Dana masuk Rp100.000 dari BCA"
        let earlier = Transaction(
            amount: 100_000,
            date: Self.fixedNow,
            status: .pending,
            source: .notification,
            parseResult: .unrecognized,
            rawText: body,
            createdAt: Self.fixedNow,
            kind: .income
        )
        await transactions.save(earlier)
        let reader = FakeGenericReader(amountTexts: [body])
        let useCase = makeUseCase(FakeParser(), genericReader: reader)

        let later = try stored(
            try await useCase(IncomingNotification(
                title: "GoPay",
                body: body,
                date: Self.fixedNow.addingTimeInterval(IntakeRules.duplicateWindow + 1),
                appName: "GoPay"
            ))
        )

        #expect(later.possibleDuplicate == false)
    }
}

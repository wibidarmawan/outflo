//
//  TransactionFormViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct TransactionFormViewModelTests {
    // MARK: - Fixtures

    private let calendar: Calendar
    private let now: Date
    private let container: AppContainer

    init() throws {
        var jakarta = Calendar(identifier: .gregorian)
        jakarta.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        calendar = jakarta
        let fixedNow = try #require(jakarta.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 12)))
        now = fixedNow
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(
            store: try OutfloStore.makeContainer(inMemory: true),
            defaults: defaults,
            calendar: jakarta,
            now: { fixedNow }
        )
    }

    private func makeViewModel(mode: TransactionFormViewModel.Mode, language: AppLanguage = .english) -> TransactionFormViewModel {
        container.makeTransactionFormViewModel(mode: mode, language: language)
    }

    private func logNotification(_ body: String, hoursAgo: Int = 1) async throws -> Transaction {
        let date = try #require(calendar.date(byAdding: .hour, value: -hoursAgo, to: now))
        let notification = IncomingNotification(title: IntakeRules.transactionTitle, body: body, date: date)
        let pending = try await container.getPendingTransactions()
        _ = try await container.logTransactionFromNotification(notification)
        let stored = try await container.getPendingTransactions()
        return try #require(stored.first { candidate in !pending.contains(candidate) })
    }

    // MARK: - Tests

    @Test func addRequiresAmountAndCategory() async throws {
        let groceries = try await container.addCategory(name: "Groceries")
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()

        #expect(!viewModel.canSave)
        viewModel.amountText = "31,000"
        #expect(!viewModel.canSave)
        viewModel.category = groceries
        #expect(viewModel.canSave)
        viewModel.amountText = "0"
        #expect(!viewModel.canSave)

        viewModel.amountText = "31,000"
        try await viewModel.save()
        let stored = try await container.getTransactions(monthContaining: now)
        #expect(stored.map(\.amount) == [31_000])
        #expect(stored.first?.status == .confirmed)
        #expect(stored.first?.source == .manual)
    }

    @Test func reviewConfirmSavesThenConfirms() async throws {
        let unrecognized = try await logNotification("You received IDR 500,000.00 from someone.")
        let groceries = try await container.addCategory(name: "Groceries")
        let viewModel = makeViewModel(mode: .review(unrecognized))
        await viewModel.load()
        #expect(!viewModel.canSave)

        viewModel.amountText = "500,000"
        viewModel.category = groceries
        viewModel.note = "  Market  "
        try await viewModel.confirm()

        #expect(try await container.getPendingTransactions().isEmpty)
        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.amount == 500_000)
        #expect(stored.status == .confirmed)
        #expect(stored.categoryID == groceries.id)
        #expect(stored.note == "Market")
    }

    @Test func amountTextParsesBothSeparators() async {
        let english = makeViewModel(mode: .add, language: .english)
        english.amountText = "31,000"
        #expect(english.amount == 31_000)
        english.amountText = "Rp7,500.50"
        #expect(english.amount == Decimal(string: "7500.50", locale: Locale(identifier: "en_US_POSIX")))

        let indonesian = makeViewModel(mode: .add, language: .indonesian)
        indonesian.amountText = "31.000"
        #expect(indonesian.amount == 31_000)
        indonesian.amountText = "7.500,50"
        #expect(indonesian.amount == Decimal(string: "7500.50", locale: Locale(identifier: "en_US_POSIX")))

        indonesian.amountText = "31a000"
        #expect(indonesian.amount == nil)
    }

    @Test func misplacedGroupSeparatorIsRejected() async {
        let english = makeViewModel(mode: .add, language: .english)
        english.amountText = "1,5"
        #expect(english.amount == nil)
        english.amountText = "1,500"
        #expect(english.amount == 1_500)
        english.amountText = "1,000,000"
        #expect(english.amount == 1_000_000)
        english.amountText = "10,00"
        #expect(english.amount == nil)

        let indonesian = makeViewModel(mode: .add, language: .indonesian)
        indonesian.amountText = "1.5"
        #expect(indonesian.amount == nil)
        indonesian.amountText = "Rp 1.000.000"
        #expect(indonesian.amount == 1_000_000)
        indonesian.amountText = "1,5"
        #expect(indonesian.amount == Decimal(string: "1.5", locale: Locale(identifier: "en_US_POSIX")))
    }

    @Test func editPrefillsAndKeepsStatus() async throws {
        let recognized = try await logNotification("You spent IDR 31,000.00 at Food & Beverage.")
        let viewModel = makeViewModel(mode: .edit(recognized))
        await viewModel.load()

        #expect(viewModel.amountText == "31,000")
        #expect(viewModel.category?.name == "Food & Beverage")
        viewModel.amountText = "32,000"
        try await viewModel.save()

        let stored = try #require(try await container.getPendingTransactions().first)
        #expect(stored.amount == 32_000)
        #expect(stored.status == .pending)
    }

    @Test func blankNoteIsStoredAsNil() async throws {
        let groceries = try await container.addCategory(name: "Groceries")
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()
        viewModel.amountText = "10,000"
        viewModel.category = groceries
        viewModel.note = "   "

        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.note == nil)
    }

    // MARK: - Category delete

    @Test func canDeleteOnlyUserCategories() async throws {
        _ = try await logNotification("You spent IDR 31,000.00 at Food & Beverage.")
        let hobby = try await container.addCategory(name: "Hobby")
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()
        let foodAndBeverage = try #require(viewModel.categories.first { $0.name == "Food & Beverage" })

        #expect(!viewModel.canDelete(foodAndBeverage))
        #expect(viewModel.canDelete(hobby))
    }

    @Test func deletingSelectedCategoryClearsIt() async throws {
        let hobby = try await container.addCategory(name: "Hobby")
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()
        viewModel.amountText = "10,000"
        viewModel.category = hobby
        #expect(viewModel.canSave)

        try await viewModel.deleteCategory(hobby)

        #expect(viewModel.category == nil)
        #expect(!viewModel.canSave)
        #expect(!viewModel.categories.contains(hobby))
        #expect(try await container.getCategories().isEmpty)
    }

    @Test func transactionCountForCategory() async throws {
        let hobby = try await container.addCategory(name: "Hobby")
        for _ in 0..<2 {
            _ = try await container.addManualTransaction(amount: 10_000, categoryID: hobby.id, note: nil, date: now)
        }
        let viewModel = makeViewModel(mode: .add)

        #expect(await viewModel.transactionCount(for: hobby) == 2)
    }

    @Test func editAfterDeletingItsCategoryStaysUncategorized() async throws {
        let hobby = try await container.addCategory(name: "Hobby")
        let manual = try await container.addManualTransaction(amount: 10_000, categoryID: hobby.id, note: nil, date: now)
        let viewModel = makeViewModel(mode: .edit(manual))
        await viewModel.load()

        try await viewModel.deleteCategory(hobby)
        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.categoryID == nil)
    }
}

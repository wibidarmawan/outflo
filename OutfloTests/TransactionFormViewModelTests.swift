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

    private func addPerson(_ name: String, owes amount: Decimal) async throws -> MoneyOwed {
        try await container.addMoneyOwed(MoneyOwedDraft(name: name, remainingAmount: amount, dueDate: nil))
    }

    private func addWallet(_ name: String) async throws -> Wallet {
        try await container.addWallet(preset: nil, name: name, balance: 1_000_000)
    }

    // MARK: - Tests

    @Test func addRequiresAmountAndCategory() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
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
        let unrecognized = try await logNotification("Your card was used.")
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        let viewModel = makeViewModel(mode: .review(unrecognized))
        await viewModel.load()
        #expect(!viewModel.canSave)

        viewModel.amountText = "500,000"
        viewModel.kind = .expense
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
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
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
        let hobby = try await container.addCategory(name: "Hobby", kind: .expense)
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()
        let foodAndBeverage = try #require(viewModel.categories.first { $0.name == "Food & Beverage" })

        #expect(!viewModel.canDelete(foodAndBeverage))
        #expect(viewModel.canDelete(hobby))
    }

    @Test func deletingSelectedCategoryClearsIt() async throws {
        let hobby = try await container.addCategory(name: "Hobby", kind: .expense)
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
        let hobby = try await container.addCategory(name: "Hobby", kind: .expense)
        for _ in 0..<2 {
            _ = try await container.addManualTransaction(kind: .expense, amount: 10_000, categoryID: hobby.id, walletID: nil, note: nil, date: now)
        }
        let viewModel = makeViewModel(mode: .add)

        #expect(await viewModel.transactionCount(for: hobby) == 2)
    }

    @Test func editAfterDeletingItsCategoryStaysUncategorized() async throws {
        let hobby = try await container.addCategory(name: "Hobby", kind: .expense)
        let manual = try await container.addManualTransaction(kind: .expense, amount: 10_000, categoryID: hobby.id, walletID: nil, note: nil, date: now)
        let viewModel = makeViewModel(mode: .edit(manual))
        await viewModel.load()

        try await viewModel.deleteCategory(hobby)
        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.categoryID == nil)
    }

    // MARK: - Kinds and wallets

    @Test func addIncomeSavesKindAndWallet() async throws {
        let salary = try await container.addCategory(name: "Salary", kind: .income)
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 0)
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()

        viewModel.kind = .income
        viewModel.amountText = "5,000,000"
        viewModel.category = salary
        viewModel.wallet = bca
        #expect(viewModel.canSave)
        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.kind == .income)
        #expect(stored.categoryID == salary.id)
        #expect(stored.walletID == bca.id)
    }

    @Test func addTransferNeedsTwoDifferentWallets() async throws {
        let bca = try await container.addWallet(preset: nil, name: "BCA", balance: 0)
        let cash = try await container.addWallet(preset: nil, name: "Pocket", balance: 0)
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()
        viewModel.kind = .transfer
        viewModel.amountText = "100,000"

        viewModel.wallet = bca
        #expect(!viewModel.canSave)
        viewModel.destinationWallet = bca
        #expect(!viewModel.canSave)
        viewModel.destinationWallet = cash
        #expect(viewModel.canSave)
        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.kind == .transfer)
        #expect(stored.walletID == bca.id)
        #expect(stored.destinationWalletID == cash.id)
        #expect(stored.categoryID == nil)
    }

    @Test func switchingKindClearsMismatchedCategory() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        let salary = try await container.addCategory(name: "Salary", kind: .income)
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()
        #expect(viewModel.kind == .expense)
        #expect(viewModel.visibleCategories == [groceries])

        viewModel.category = groceries
        viewModel.kind = .expense
        #expect(viewModel.category == groceries)
        viewModel.kind = .income
        #expect(viewModel.category == nil)
        #expect(viewModel.visibleCategories == [salary])

        viewModel.category = salary
        viewModel.kind = .transfer
        #expect(viewModel.category == nil)
        #expect(viewModel.visibleCategories.isEmpty)
    }

    @Test func reviewUnknownKindNeedsChoice() async throws {
        let unrecognized = try await logNotification("Your card was used.")
        #expect(unrecognized.kind == nil)
        let viewModel = makeViewModel(mode: .review(unrecognized))
        await viewModel.load()
        #expect(viewModel.kind == nil)

        viewModel.amountText = "500,000"
        #expect(!viewModel.canSave)
        await #expect(throws: DomainError.self) { try await viewModel.save() }
        viewModel.kind = .expense
        #expect(viewModel.canSave)
        try await viewModel.confirm()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.kind == .expense)
        #expect(stored.amount == 500_000)
        #expect(stored.status == .confirmed)
    }

    @Test func editIncomeToTransferMovesWallet() async throws {
        let salary = try await container.addCategory(name: "Salary", kind: .income)
        let walletA = try await container.addWallet(preset: nil, name: "Wallet A", balance: 0)
        let walletB = try await container.addWallet(preset: nil, name: "Wallet B", balance: 0)
        let income = try await container.addManualTransaction(kind: .income, amount: 200_000, categoryID: salary.id, walletID: walletA.id, note: nil, date: now)
        let viewModel = makeViewModel(mode: .edit(income))
        await viewModel.load()
        #expect(viewModel.wallet == walletA)

        viewModel.kind = .transfer
        #expect(viewModel.destinationWallet == walletA)
        viewModel.wallet = walletB
        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.kind == .transfer)
        #expect(stored.walletID == walletB.id)
        #expect(stored.destinationWalletID == walletA.id)
        #expect(stored.categoryID == nil)
    }

    @Test func createCategoryUsesFormKind() async throws {
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()
        viewModel.kind = .income

        try await viewModel.createCategory(named: "Gaji")

        let stored = try #require(try await container.getCategories().first { $0.name == "Gaji" })
        #expect(stored.kind == .income)
        #expect(viewModel.category == stored)
        #expect(viewModel.visibleCategories == [stored])
    }

    @Test func incomeThroughExpenseToTransferKeepsWalletAsDestination() async throws {
        let salary = try await container.addCategory(name: "Salary", kind: .income)
        let walletA = try await container.addWallet(preset: nil, name: "Wallet A", balance: 0)
        let walletB = try await container.addWallet(preset: nil, name: "Wallet B", balance: 0)
        let income = try await container.addManualTransaction(kind: .income, amount: 200_000, categoryID: salary.id, walletID: walletA.id, note: nil, date: now)
        let viewModel = makeViewModel(mode: .edit(income))
        await viewModel.load()

        viewModel.kind = .expense
        #expect(viewModel.wallet == walletA)
        viewModel.kind = .transfer
        #expect(viewModel.wallet == nil)
        #expect(viewModel.destinationWallet == walletA)
        viewModel.wallet = walletB
        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.walletID == walletB.id)
        #expect(stored.destinationWalletID == walletA.id)
    }

    @Test func failedWalletLoadKeepsStoredWallet() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        let walletA = try await container.addWallet(preset: nil, name: "Wallet A", balance: 0)
        let expense = try await container.addManualTransaction(kind: .expense, amount: 10_000, categoryID: groceries.id, walletID: walletA.id, note: nil, date: now)
        let viewModel = TransactionFormViewModel(
            mode: .edit(expense),
            language: .english,
            updateTransaction: container.updateTransaction,
            addManualTransaction: container.addManualTransaction,
            addTransfer: container.addTransfer,
            saveMoneyOwedTransfer: container.saveMoneyOwedTransfer,
            getMoneyOwed: container.getMoneyOwed,
            confirmTransaction: container.confirmTransaction,
            getCategories: container.getCategories,
            getWallets: GetWallets(wallets: FailingWalletRepository()),
            addCategory: container.addCategory,
            deleteCategory: container.deleteCategory,
            countCategoryTransactions: container.countCategoryTransactions,
            suggestCategoryRule: container.suggestCategoryRule,
            rememberCategoryRule: container.rememberCategoryRule,
            countRuleMatches: container.countRuleMatches,
            applyCategoryRuleToPending: container.applyCategoryRuleToPending,
            now: { [now] in now }
        )
        await viewModel.load()
        #expect(viewModel.wallet == nil)

        viewModel.note = "Market"
        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.note == "Market")
        #expect(stored.walletID == walletA.id)
    }

    // MARK: - Label memory

    @Test func pickingCategoryClearsGuess() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let guessed = try await logNotification("You spent IDR 200,000.00 at Business Expense.")
        #expect(guessed.categoryGuessed)
        let other = try #require(try await container.getCategories().first { $0.kind == .expense && $0.isOther })

        let viewModel = makeViewModel(mode: .review(guessed))
        await viewModel.load()
        viewModel.pick(other)
        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first { $0.id == guessed.id })
        #expect(stored.categoryGuessed == false)
        #expect(stored.categoryID == other.id)
    }

    @Test func reviewChangeOffersRule() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let row = try await logNotification("You spent IDR 45,000.00 at Groceries.")
        let food = try #require(try await container.getCategories().first { $0.kind == .expense && $0.presetKey == "food" })

        let viewModel = makeViewModel(mode: .review(row))
        await viewModel.load()
        viewModel.pick(food)
        try await viewModel.confirm()

        #expect(viewModel.ruleSuggestion == CategoryRuleSuggestion(label: "Groceries", kind: .expense, categoryID: food.id))
        #expect(viewModel.ruleSuggestionCategory == food)
    }

    @Test func noRuleOfferWithoutLabel() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let categories = try await container.getCategories()
        let groceries = try #require(categories.first { $0.kind == .expense && $0.presetKey == "groceries" })
        let food = try #require(categories.first { $0.kind == .expense && $0.presetKey == "food" })
        let manual = try await container.addManualTransaction(
            kind: .expense, amount: 30_000, categoryID: groceries.id, walletID: nil, note: "Lunch", date: now
        )

        let viewModel = makeViewModel(mode: .edit(manual))
        await viewModel.load()
        viewModel.pick(food)
        try await viewModel.save()

        #expect(viewModel.ruleSuggestion == nil)
    }

    @Test func rememberThenApplyUpdatesOtherPending() async throws {
        try await container.applyCategoryPresets(CategoryPresets.defaultSelection)
        let first = try await logNotification("You spent IDR 45,000.00 at Groceries.", hoursAgo: 3)
        let second = try await logNotification("You spent IDR 25,000.00 at Groceries.", hoursAgo: 2)
        let third = try await logNotification("You spent IDR 15,000.00 at Groceries.", hoursAgo: 1)
        let food = try #require(try await container.getCategories().first { $0.kind == .expense && $0.presetKey == "food" })

        let viewModel = makeViewModel(mode: .review(first))
        await viewModel.load()
        viewModel.pick(food)
        try await viewModel.confirm()

        try await viewModel.rememberSuggestedRule()
        #expect(viewModel.pendingMatchCount == 2)

        try await viewModel.applySuggestedRuleToPending()

        let pending = try await container.getPendingTransactions()
        #expect(pending.first { $0.id == second.id }?.categoryID == food.id)
        #expect(pending.first { $0.id == third.id }?.categoryID == food.id)
    }

    @Test func reviewAsTransferStartsOnTransfer() async throws {
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 500_000)
        let expense = try await logNotification("You spent IDR 100,000.00 at Account Transfer.")
        #expect(expense.kind == .expense)
        #expect(expense.walletID == bca.id)

        let viewModel = makeViewModel(mode: .reviewAsTransfer(expense))
        await viewModel.load()

        #expect(viewModel.kind == .transfer)
        #expect(viewModel.wallet == bca)
        #expect(viewModel.destinationWallet == nil)
        #expect(viewModel.category == nil)
    }

    // MARK: - Opening balance

    @Test func formNamesTheWalletsWhoseBalanceStartsLater() async throws {
        let bca = try await container.addWallet(preset: WalletPresets.bca, name: "", balance: 500_000)
        let arisan = try await container.addWallet(preset: nil, name: "Arisan", balance: 0)
        let viewModel = makeViewModel(mode: .add)
        await viewModel.load()
        viewModel.kind = .income
        viewModel.wallet = bca

        viewModel.date = now
        #expect(viewModel.walletsOpenedLater.isEmpty)
        viewModel.date = now.addingTimeInterval(-60)
        #expect(viewModel.walletsOpenedLater == [bca])

        viewModel.wallet = nil
        #expect(viewModel.walletsOpenedLater.isEmpty)

        viewModel.kind = .transfer
        viewModel.wallet = bca
        viewModel.destinationWallet = arisan
        #expect(viewModel.walletsOpenedLater == [bca, arisan])
    }

    // MARK: - Loans and repayments

    @Test func choosingAPersonClearsTheSameSideWallet() async throws {
        let bca = try await addWallet("BCA")
        let cash = try await addWallet("Cash")
        let budi = try await addPerson("Budi", owes: 100_000)
        let viewModel = makeViewModel(mode: .addTransfer)
        await viewModel.load()
        viewModel.wallet = bca
        viewModel.destinationWallet = cash

        viewModel.choose(.existing(id: budi.id), name: "Budi", side: .to)

        #expect(viewModel.wallet == bca)
        #expect(viewModel.destinationWallet == nil)
        #expect(viewModel.partyChoice?.side == .to)
    }

    @Test func onlyOneSideCanBeAPerson() async throws {
        let bca = try await addWallet("BCA")
        let budi = try await addPerson("Budi", owes: 100_000)
        let viewModel = makeViewModel(mode: .addTransfer)
        await viewModel.load()

        viewModel.choose(.existing(id: budi.id), name: "Budi", side: .to)
        viewModel.choose(.existing(id: budi.id), name: "Budi", side: .from)
        #expect(viewModel.partyChoice?.side == .from)

        viewModel.wallet = bca
        #expect(viewModel.partyChoice == nil)
    }

    @Test func returnLargerThanOwedDisablesSave() async throws {
        let bca = try await addWallet("BCA")
        let budi = try await addPerson("Budi", owes: 100_000)
        let viewModel = makeViewModel(mode: .addTransfer)
        await viewModel.load()
        viewModel.choose(.existing(id: budi.id), name: "Budi", side: .from)
        viewModel.destinationWallet = bca

        viewModel.amountText = "100,001"
        #expect(viewModel.exceededMoneyOwed?.name == "Budi")
        #expect(!viewModel.canSave)

        viewModel.amountText = "100,000"
        #expect(viewModel.exceededMoneyOwed == nil)
        #expect(viewModel.canSave)
    }

    @Test func savingWithANewPersonLinksTheTransfer() async throws {
        let bca = try await addWallet("BCA")
        let viewModel = makeViewModel(mode: .addTransfer)
        await viewModel.load()
        viewModel.amountText = "500,000"
        viewModel.wallet = bca
        #expect(!viewModel.canSave)
        viewModel.choose(.new(name: "Sari"), name: "Sari", side: .to)

        try await viewModel.save()

        let overview = try await container.getMoneyOwed()
        #expect(overview.active.map(\.name) == ["Sari"])
        #expect(overview.total == 500_000)
        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.moneyOwedID == overview.active.first?.id)
        #expect(stored.destinationWalletID == nil)
    }

    @Test func openingALinkedRowShowsThePerson() async throws {
        let bca = try await addWallet("BCA")
        let budi = try await addPerson("Budi", owes: 100_000)
        let back = try await container.saveMoneyOwedTransfer(
            id: nil, amount: 100_000, date: now, note: nil,
            party: .existing(id: budi.id), direction: .returned(toWalletID: bca.id)
        )
        let viewModel = makeViewModel(mode: .edit(back))

        await viewModel.load()

        #expect(viewModel.partyChoice == .init(side: .from, party: .existing(id: budi.id), name: "Budi"))
        #expect(viewModel.destinationWallet == bca)
        // What this row gave back is owed again while it is edited.
        #expect(viewModel.parties(for: .from).map(\.remainingAmount) == [100_000])
        #expect(viewModel.canSave)
    }

    @Test func switchingKindAndBackKeepsThePerson() async throws {
        let bca = try await addWallet("BCA")
        let budi = try await addPerson("Budi", owes: 100_000)
        let back = try await container.saveMoneyOwedTransfer(
            id: nil, amount: 100_000, date: now, note: nil,
            party: .existing(id: budi.id), direction: .returned(toWalletID: bca.id)
        )
        let viewModel = makeViewModel(mode: .edit(back))
        await viewModel.load()

        viewModel.kind = .expense
        viewModel.kind = .transfer

        #expect(viewModel.partyChoice == .init(side: .from, party: .existing(id: budi.id), name: "Budi"))
        #expect(viewModel.wallet == nil)
        #expect(viewModel.destinationWallet == bca)
        #expect(viewModel.canSave)
    }

    @Test func choosingAWalletInsteadOfThePersonRemovesTheLink() async throws {
        let bca = try await addWallet("BCA")
        let cash = try await addWallet("Cash")
        let budi = try await addPerson("Budi", owes: 1)
        let loan = try await container.saveMoneyOwedTransfer(
            id: nil, amount: 500_000, date: now, note: nil,
            party: .existing(id: budi.id), direction: .lent(fromWalletID: bca.id)
        )
        let viewModel = makeViewModel(mode: .edit(loan))
        await viewModel.load()

        viewModel.destinationWallet = cash
        try await viewModel.save()

        let stored = try #require(try await container.getTransactions(monthContaining: now).first)
        #expect(stored.moneyOwedID == nil)
        #expect(stored.destinationWalletID == cash.id)
        #expect(try await container.getMoneyOwed().total == 1)
    }
}

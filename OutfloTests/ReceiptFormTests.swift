//
//  ReceiptFormTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

/// The transaction form opened from a scanned receipt, or directly on Transfer.
@MainActor
@Suite struct ReceiptFormTests {
    // MARK: - Fixtures

    private static let store = "WARUNG BU TINI"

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

    private func date(hoursAgo: Int) throws -> Date {
        try #require(calendar.date(byAdding: .hour, value: -hoursAgo, to: now))
    }

    private func makeScanViewModel(
        amount: Decimal? = 45_000,
        store: String? = Self.store,
        date: Date? = nil,
        categoryID: UUID? = nil
    ) -> TransactionFormViewModel {
        let suggestion = ReceiptSuggestion(amount: amount, store: store, date: date ?? now, categoryID: categoryID)
        let draft = ReceiptDraft(suggestion: suggestion, imageData: Data([1]))
        return container.makeTransactionFormViewModel(mode: .scan(draft), language: .english)
    }

    private func logPayment(_ amountText: String, hoursAgo: Int = 1) async throws {
        let notification = IncomingNotification(
            title: IntakeRules.transactionTitle,
            body: "You spent IDR \(amountText) at Food & Beverage.",
            date: try date(hoursAgo: hoursAgo)
        )
        _ = try await container.logTransactionFromNotification(notification)
    }

    private func storedTransactions() async throws -> [Domain.Transaction] {
        try await container.getTransactions(monthContaining: now)
    }

    // MARK: - Opening

    @Test func scanOffersNoPeople() async throws {
        _ = try await container.addMoneyOwed(MoneyOwedDraft(name: "Budi", remainingAmount: 100_000, dueDate: nil))
        let viewModel = makeScanViewModel()

        await viewModel.load()

        #expect(!viewModel.offersPeople)
        #expect(viewModel.parties(for: .to).isEmpty)
    }

    @Test func scanPrefillsForm() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        _ = try await container.addWallet(preset: nil, name: "Wallet A", balance: 0)
        let printedDate = try date(hoursAgo: 5)
        let viewModel = makeScanViewModel(date: printedDate, categoryID: groceries.id)
        await viewModel.load()
        await viewModel.refreshReceiptMatch()

        #expect(viewModel.kind == .expense)
        #expect(viewModel.amountText == "45,000")
        #expect(viewModel.store == Self.store)
        #expect(viewModel.date == printedDate)
        #expect(viewModel.category == groceries)
        #expect(viewModel.wallet == nil)
        #expect(viewModel.receiptMatch == nil)
        #expect(viewModel.canSave)
    }

    @Test func scanWithoutCategoryNeedsOne() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        let viewModel = makeScanViewModel()
        await viewModel.load()

        #expect(!viewModel.canSave)
        viewModel.pick(groceries)
        #expect(viewModel.canSave)
    }

    @Test func emptyScanOpensEditableForm() async throws {
        let viewModel = makeScanViewModel(amount: nil, store: nil)
        await viewModel.load()
        await viewModel.refreshReceiptMatch()

        #expect(viewModel.amountText.isEmpty)
        #expect(viewModel.store.isEmpty)
        #expect(viewModel.date == now)
        #expect(!viewModel.canSave)
    }

    @Test func addTransferStartsOnTransfer() async throws {
        let walletA = try await container.addWallet(preset: nil, name: "Wallet A", balance: 0)
        let walletB = try await container.addWallet(preset: nil, name: "Wallet B", balance: 0)
        let viewModel = container.makeTransactionFormViewModel(mode: .addTransfer, language: .english)
        await viewModel.load()
        #expect(viewModel.kind == .transfer)

        viewModel.amountText = "10,000"
        viewModel.wallet = walletA
        viewModel.destinationWallet = walletB
        try await viewModel.save()

        let stored = try await storedTransactions()
        #expect(stored.map(\.kind) == [.transfer])
        #expect(stored.map(\.source) == [.manual])
    }

    // MARK: - Saving

    @Test func scanSavesSourceLabelAndNote() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        let viewModel = makeScanViewModel(store: "  \(Self.store) ")
        await viewModel.load()
        viewModel.pick(groceries)
        viewModel.note = "lunch"

        try await viewModel.save()

        let stored = try await storedTransactions()
        #expect(stored.count == 1)
        #expect(stored.first?.source == .scan)
        #expect(stored.first?.status == .confirmed)
        #expect(stored.first?.label == Self.store)
        #expect(stored.first?.note == "WARUNG BU TINI · lunch")
    }

    @Test func scannedTransferLeavesOutTheHiddenStore() async throws {
        let walletA = try await container.addWallet(preset: nil, name: "Wallet A", balance: 0)
        let walletB = try await container.addWallet(preset: nil, name: "Wallet B", balance: 0)
        let viewModel = makeScanViewModel()
        await viewModel.load()
        viewModel.kind = .transfer
        viewModel.wallet = walletA
        viewModel.destinationWallet = walletB

        try await viewModel.save()

        let stored = try #require(try await storedTransactions().first)
        #expect(stored.source == .scan)
        #expect(stored.label == nil)
        #expect(stored.note == nil)
        #expect(viewModel.ruleSuggestion == nil)
    }

    // MARK: - Matching a notification

    @Test func addWaitsForMatchDecision() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        try await logPayment("45,000.00")
        let viewModel = makeScanViewModel(categoryID: groceries.id)
        await viewModel.load()
        await viewModel.refreshReceiptMatch()

        #expect(viewModel.receiptMatch?.amount == 45_000)
        #expect(!viewModel.canSave)

        viewModel.keepSeparate()
        #expect(viewModel.receiptMatch == nil)
        #expect(viewModel.canSave)

        await viewModel.refreshReceiptMatch()
        #expect(viewModel.receiptMatch == nil)
        try await viewModel.save()
        #expect(try await storedTransactions().count == 2)
    }

    @Test func matchFollowsEditedAmount() async throws {
        try await logPayment("45,000.00")
        let viewModel = makeScanViewModel(amount: 4_500)
        await viewModel.load()
        await viewModel.refreshReceiptMatch()
        #expect(viewModel.receiptMatch == nil)

        viewModel.amountText = "45,000"
        await viewModel.refreshReceiptMatch()
        #expect(viewModel.receiptMatch != nil)

        viewModel.amountText = ""
        await viewModel.refreshReceiptMatch()
        #expect(viewModel.receiptMatch == nil)
    }

    @Test func incomeKindHasNoMatch() async throws {
        try await logPayment("45,000.00")
        let viewModel = makeScanViewModel()
        await viewModel.load()
        viewModel.kind = .income
        await viewModel.refreshReceiptMatch()
        #expect(viewModel.receiptMatch == nil)
    }

    @Test func transferMergesWithItsNotification() async throws {
        let walletA = try await container.addWallet(preset: nil, name: "Wallet A", balance: 0)
        let walletB = try await container.addWallet(preset: nil, name: "Wallet B", balance: 0)
        try await logPayment("45,000.00")
        let payment = try #require(try await storedTransactions().first)
        let viewModel = makeScanViewModel()
        await viewModel.load()
        viewModel.kind = .transfer
        viewModel.note = "top up"
        await viewModel.refreshReceiptMatch()
        #expect(viewModel.receiptMatch?.id == payment.id)
        #expect(!viewModel.canSave)
        #expect(!viewModel.canMergeReceipt)

        viewModel.wallet = walletA
        viewModel.destinationWallet = walletB
        #expect(viewModel.canMergeReceipt)
        try await viewModel.mergeReceipt()

        let stored = try await storedTransactions()
        #expect(stored.count == 1)
        #expect(stored.first?.id == payment.id)
        #expect(stored.first?.kind == .transfer)
        #expect(stored.first?.status == .confirmed)
        #expect(stored.first?.destinationWalletID == walletB.id)
        #expect(stored.first?.note == "top up")
        #expect(viewModel.ruleSuggestion == nil)
    }

    @Test func transferToItsOwnSourceCannotMerge() async throws {
        let walletA = try await container.addWallet(preset: nil, name: "Wallet A", balance: 0)
        let walletB = try await container.addWallet(preset: nil, name: "Wallet B", balance: 0)
        try await logPayment("45,000.00")
        let viewModel = makeScanViewModel()
        await viewModel.load()
        viewModel.kind = .transfer
        await viewModel.refreshReceiptMatch()

        viewModel.wallet = walletA
        viewModel.destinationWallet = walletA
        #expect(!viewModel.canMergeReceipt)
        #expect(viewModel.mergesIntoSameWallet)

        viewModel.destinationWallet = walletB
        #expect(viewModel.canMergeReceipt)
        #expect(!viewModel.mergesIntoSameWallet)
    }

    /// The notification's wallet wins over From, so To is compared with that one.
    @Test func transferToTheNotificationWalletCannotMerge() async throws {
        let walletA = try await container.addWallet(preset: nil, name: "Wallet A", balance: 0)
        let walletB = try await container.addWallet(preset: nil, name: "Wallet B", balance: 0)
        try await logPayment("45,000.00")
        var payment = try #require(try await storedTransactions().first)
        payment.walletID = walletA.id
        try await container.updateTransaction(payment)
        let viewModel = makeScanViewModel()
        await viewModel.load()
        viewModel.kind = .transfer
        await viewModel.refreshReceiptMatch()

        viewModel.wallet = walletB
        viewModel.destinationWallet = walletA
        #expect(!viewModel.canMergeReceipt)
        #expect(viewModel.mergesIntoSameWallet)

        viewModel.destinationWallet = walletB
        #expect(viewModel.canMergeReceipt)
    }

    @Test func saveStopsWhenMatchArrivedMeanwhile() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        let viewModel = makeScanViewModel(categoryID: groceries.id)
        await viewModel.load()
        await viewModel.refreshReceiptMatch()
        #expect(viewModel.canSave)
        try await logPayment("45,000.00")

        await #expect(throws: ReceiptFormError.matchFound) {
            try await viewModel.save()
        }
        #expect(viewModel.receiptMatch != nil)
        #expect(try await storedTransactions().count == 1)
    }

    @Test func mergeWithoutCategoryKeepsNotificationCategory() async throws {
        try await logPayment("45,000.00")
        let payment = try #require(try await storedTransactions().first)
        let viewModel = makeScanViewModel()
        await viewModel.load()
        await viewModel.refreshReceiptMatch()

        try await viewModel.mergeReceipt()

        let stored = try await storedTransactions()
        #expect(stored.count == 1)
        #expect(stored.first?.id == payment.id)
        #expect(stored.first?.status == .confirmed)
        #expect(stored.first?.categoryID == payment.categoryID)
        #expect(stored.first?.note == Self.store)
        #expect(viewModel.receiptMatch == nil)
        #expect(viewModel.ruleSuggestion == nil)
    }

    @Test func mergeOfDeletedNotificationFails() async throws {
        try await logPayment("45,000.00")
        let payment = try #require(try await storedTransactions().first)
        let viewModel = makeScanViewModel()
        await viewModel.load()
        await viewModel.refreshReceiptMatch()
        try await container.deleteTransaction(id: payment.id)

        await #expect(throws: DomainError.notFound) {
            try await viewModel.mergeReceipt()
        }
        await viewModel.refreshReceiptMatch()
        #expect(viewModel.receiptMatch == nil)
        #expect(try await storedTransactions().isEmpty)
    }

    // MARK: - Label memory

    @Test func scanOffersToRememberStore() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        let viewModel = makeScanViewModel()
        await viewModel.load()
        viewModel.pick(groceries)
        try await viewModel.save()
        let expected = CategoryRuleSuggestion(label: Self.store, kind: .expense, categoryID: groceries.id)
        #expect(viewModel.ruleSuggestion == expected)

        _ = try await container.rememberCategoryRule(expected)
        let remembered = makeScanViewModel(categoryID: groceries.id)
        await remembered.load()
        try await remembered.save()
        #expect(remembered.ruleSuggestion == nil)
    }

    /// A misread store can match another store's rule; the corrected name still has no rule of its own.
    @Test func correctedStoreIsOfferedWithTheSuggestedCategory() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        let misread = CategoryRuleSuggestion(label: "WARUNG BU TINA", kind: .expense, categoryID: groceries.id)
        _ = try await container.rememberCategoryRule(misread)
        let viewModel = makeScanViewModel(store: misread.label, categoryID: groceries.id)
        await viewModel.load()
        viewModel.store = Self.store

        try await viewModel.save()

        let expected = CategoryRuleSuggestion(label: Self.store, kind: .expense, categoryID: groceries.id)
        #expect(viewModel.ruleSuggestion == expected)
    }

    @Test func mergeOffersToRememberStore() async throws {
        let groceries = try await container.addCategory(name: "Groceries", kind: .expense)
        try await logPayment("45,000.00")
        let viewModel = makeScanViewModel()
        await viewModel.load()
        await viewModel.refreshReceiptMatch()
        viewModel.pick(groceries)

        try await viewModel.mergeReceipt()

        #expect(viewModel.ruleSuggestion?.label == Self.store)
        #expect(viewModel.ruleSuggestion?.categoryID == groceries.id)
        #expect(try await storedTransactions().map(\.categoryID) == [groceries.id])
    }
}

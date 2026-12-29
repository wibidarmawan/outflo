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
    private let groceries = Domain.Category(name: "Groceries", origin: .bca, colorKey: .green, symbolName: "cart.fill")
    private let salary = Domain.Category(name: "Gaji", origin: .user, colorKey: .teal, symbolName: "banknote", kind: .income)

    private func addManual(_ repository: FakeTransactionRepository) -> AddManualTransaction {
        AddManualTransaction(
            transactions: repository,
            categories: FakeCategoryRepository([groceries, salary]),
            now: { Fixtures.referenceDate }
        )
    }

    private func update(_ repository: FakeTransactionRepository) -> UpdateTransaction {
        UpdateTransaction(transactions: repository, categories: FakeCategoryRepository([groceries, salary]), moneyOwed: FakeMoneyOwedRepository())
    }

    @Test func pendingOrderPutsUnrecognizedFirst() async throws {
        let older = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-100))
        let newer = Fixtures.make(date: Fixtures.referenceDate)
        let duplicate = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-200), possibleDuplicate: true)
        let unrecognized = Fixtures.make(amount: nil, date: Fixtures.referenceDate.addingTimeInterval(-300), parseResult: .unrecognized)
        let confirmed = Fixtures.make(status: .confirmed)
        let repository = FakeTransactionRepository([older, newer, duplicate, unrecognized, confirmed])

        let pending = try await GetPendingTransactions(transactions: repository)()

        #expect(pending.map(\.id) == [unrecognized.id, duplicate.id, newer.id, older.id])
        #expect(try await GetReviewCounts(transactions: repository)().waiting == 4)
    }

    @Test func pendingOrderPutsUnknownKindAfterUnrecognized() async throws {
        let newest = Fixtures.make(date: Fixtures.referenceDate)
        let duplicate = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-100), possibleDuplicate: true)
        let unknownKind = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-200), kind: nil)
        let unrecognized = Fixtures.make(amount: nil, date: Fixtures.referenceDate.addingTimeInterval(-300), parseResult: .unrecognized, kind: nil)
        let repository = FakeTransactionRepository([newest, duplicate, unknownKind, unrecognized])

        let pending = try await GetPendingTransactions(transactions: repository)()

        #expect(pending.map(\.id) == [unrecognized.id, unknownKind.id, duplicate.id, newest.id])
    }

    @Test func pendingOrderPutsGuessedAfterDuplicates() async throws {
        let newest = Fixtures.make(date: Fixtures.referenceDate)
        let guessed = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-50), categoryGuessed: true)
        let duplicate = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-100), possibleDuplicate: true)
        let unknownKind = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-200), kind: nil)
        let unrecognized = Fixtures.make(amount: nil, date: Fixtures.referenceDate.addingTimeInterval(-300), parseResult: .unrecognized, kind: nil)
        let repository = FakeTransactionRepository([newest, guessed, duplicate, unknownKind, unrecognized])

        let pending = try await GetPendingTransactions(transactions: repository)()

        #expect(pending.map(\.id) == [unrecognized.id, unknownKind.id, duplicate.id, guessed.id, newest.id])
    }

    @Test func pendingOrderPutsMissingWalletBeforeGuessed() async throws {
        let walletID = UUID()
        let newest = Fixtures.make(date: Fixtures.referenceDate, walletID: walletID)
        let guessed = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-50), walletID: walletID, categoryGuessed: true)
        let missingWallet = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-100), walletID: nil)
        let duplicate = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-200), possibleDuplicate: true, walletID: walletID)
        let repository = FakeTransactionRepository([newest, guessed, missingWallet, duplicate])

        let pending = try await GetPendingTransactions(transactions: repository)()

        #expect(pending.map(\.id) == [duplicate.id, missingWallet.id, guessed.id, newest.id])
    }

    @Test func reviewCountsSeparatePromosAndCoverEveryMonth() async throws {
        let lastMonth = Fixtures.make(date: Fixtures.referenceDate.addingTimeInterval(-40 * 86_400))
        let unrecognized = Fixtures.make(amount: nil, parseResult: .unrecognized, kind: nil)
        var promo = Fixtures.make()
        promo.possiblePromo = true
        let confirmed = Fixtures.make(status: .confirmed)
        let repository = FakeTransactionRepository([lastMonth, unrecognized, promo, confirmed])

        #expect(try await GetReviewCounts(transactions: repository)() == ReviewCounts(waiting: 2, promos: 1))
    }

    @Test func reviewCountsAreZeroWithoutPendingRows() async throws {
        let repository = FakeTransactionRepository([Fixtures.make(status: .confirmed)])
        #expect(try await GetReviewCounts(transactions: repository)() == ReviewCounts())
    }

    @Test func deletePendingPromosKeepsConfirmedAndOtherRows() async throws {
        let regularPending = Fixtures.make()
        var firstPromo = Fixtures.make()
        firstPromo.possiblePromo = true
        var secondPromo = Fixtures.make()
        secondPromo.possiblePromo = true
        var confirmedPromo = Fixtures.make(status: .confirmed)
        confirmedPromo.possiblePromo = true
        let repository = FakeTransactionRepository([regularPending, firstPromo, secondPromo, confirmedPromo])
        let deletePromos = DeletePendingPromos(transactions: repository)

        let deleted = try await deletePromos()

        #expect(deleted == 2)
        #expect(await repository.all() == [regularPending, confirmedPromo])
        #expect(await repository.deleteAllCount == 1)

        let deletedAgain = try await deletePromos()
        #expect(deletedAgain == 0)
        #expect(await repository.deleteAllCount == 1)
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
        let findMatches = FindTransferMatches(transactions: repository, dismissals: FakeTransferDismissalRepository())

        let confirmedCount = try await ConfirmAllPendingTransactions(
            transactions: repository,
            findTransferMatches: findMatches
        )()

        #expect(confirmedCount == 3)
        let stillPending = try await GetPendingTransactions(transactions: repository)()
        #expect(stillPending.map(\.id) == [unrecognized.id])
        #expect(try await GetReviewCounts(transactions: repository)() == ReviewCounts(waiting: 1))
    }

    @Test func confirmRulesOnTransaction() {
        #expect(Fixtures.make().canBeConfirmedInBulk)
        #expect(!Fixtures.make(amount: nil, parseResult: .unrecognized).canBeConfirmed)
        #expect(Fixtures.make(parseResult: .unrecognized).canBeConfirmed)
        #expect(!Fixtures.make(parseResult: .unrecognized).canBeConfirmedInBulk)
        #expect(!Fixtures.make(status: .confirmed).canBeConfirmedInBulk)
        #expect(!Fixtures.make(kind: nil).canBeConfirmedInBulk)
    }

    @Test func confirmAllWritesOnce() async throws {
        let repository = FakeTransactionRepository((0..<3).map { _ in Fixtures.make() })
        let findMatches = FindTransferMatches(transactions: repository, dismissals: FakeTransferDismissalRepository())

        _ = try await ConfirmAllPendingTransactions(
            transactions: repository,
            findTransferMatches: findMatches
        )()

        #expect(await repository.saveCount == 0)
        #expect(await repository.saveAllCount == 1)
    }

    @Test func confirmAllSkipsMatchedRows() async throws {
        let bcaID = UUID()
        let goPayID = UUID()
        let outgoing = Fixtures.make(
            amount: 101_000,
            date: Fixtures.referenceDate,
            kind: .expense,
            walletID: bcaID
        )
        let incoming = Fixtures.make(
            amount: 100_000,
            date: Fixtures.referenceDate.addingTimeInterval(120),
            kind: .income,
            walletID: goPayID
        )
        let regular = Fixtures.make(
            amount: 25_000,
            date: Fixtures.referenceDate.addingTimeInterval(3_600),
            kind: .expense,
            walletID: bcaID
        )
        let repository = FakeTransactionRepository([outgoing, incoming, regular])
        let findMatches = FindTransferMatches(transactions: repository, dismissals: FakeTransferDismissalRepository())

        let confirmedCount = try await ConfirmAllPendingTransactions(
            transactions: repository,
            findTransferMatches: findMatches
        )()

        #expect(confirmedCount == 1)
        #expect(await repository.transaction(id: regular.id)?.status == .confirmed)
        #expect(await repository.transaction(id: outgoing.id)?.status == .pending)
        #expect(await repository.transaction(id: incoming.id)?.status == .pending)
    }

    @Test func updateKeepsConfirmedStatus() async throws {
        let confirmed = Fixtures.make(status: .confirmed)
        let repository = FakeTransactionRepository([confirmed])
        var edited = confirmed
        edited.amount = 25_000
        edited.status = .pending

        try await update(repository)(edited)

        let saved = try #require(await repository.transaction(id: confirmed.id))
        #expect(saved.amount == 25_000)
        #expect(saved.status == .confirmed)
    }

    @Test func updateRejectsAdjustmentChange() async throws {
        let adjustment = Fixtures.make(amount: -5_000, status: .confirmed, kind: .adjustment, walletID: UUID())
        let expense = Fixtures.make()
        let repository = FakeTransactionRepository([adjustment, expense])
        var adjustmentAsExpense = adjustment
        adjustmentAsExpense.kind = .expense
        var expenseAsAdjustment = expense
        expenseAsAdjustment.kind = .adjustment

        await #expect(throws: DomainError.cannotChangeAdjustment) {
            try await update(repository)(adjustmentAsExpense)
        }
        await #expect(throws: DomainError.cannotChangeAdjustment) {
            try await update(repository)(expenseAsAdjustment)
        }
        #expect(await repository.all() == [adjustment, expense])

        var editedAdjustment = adjustment
        editedAdjustment.amount = -7_000
        try await update(repository)(editedAdjustment)
        #expect(await repository.transaction(id: adjustment.id)?.amount == -7_000)
        editedAdjustment.amount = 0
        await #expect(throws: DomainError.invalidAmount) {
            try await update(repository)(editedAdjustment)
        }
    }

    @Test func updateRejectsTransferWithoutTwoWallets() async throws {
        let walletID = UUID()
        let expense = Fixtures.make(walletID: walletID)
        let repository = FakeTransactionRepository([expense])
        var withoutDestination = expense.convertingKind(to: .transfer)
        withoutDestination.walletID = walletID
        var sameWallets = withoutDestination
        sameWallets.destinationWalletID = walletID
        var withCategory = withoutDestination
        withCategory.destinationWalletID = UUID()
        withCategory.categoryID = groceries.id

        await #expect(throws: DomainError.missingWallet) {
            try await update(repository)(withoutDestination)
        }
        await #expect(throws: DomainError.sameWallet) {
            try await update(repository)(sameWallets)
        }
        await #expect(throws: DomainError.categoryKindMismatch) {
            try await update(repository)(withCategory)
        }
        #expect(await repository.all() == [expense])

        var valid = withoutDestination
        valid.destinationWalletID = UUID()
        try await update(repository)(valid)
        #expect(await repository.transaction(id: expense.id)?.kind == .transfer)
    }

    @Test func updateRejectsCategoryKindMismatch() async throws {
        let expense = Fixtures.make(categoryID: groceries.id)
        let repository = FakeTransactionRepository([expense])
        var withIncomeCategory = expense
        withIncomeCategory.categoryID = salary.id
        var asIncome = expense.convertingKind(to: .income)
        asIncome.categoryID = groceries.id

        await #expect(throws: DomainError.categoryKindMismatch) {
            try await update(repository)(withIncomeCategory)
        }
        await #expect(throws: DomainError.categoryKindMismatch) {
            try await update(repository)(asIncome)
        }
        #expect(await repository.all() == [expense])

        var uncategorizedIncome = expense.convertingKind(to: .income)
        try await update(repository)(uncategorizedIncome)
        uncategorizedIncome.categoryID = salary.id
        try await update(repository)(uncategorizedIncome)
        #expect(await repository.transaction(id: expense.id)?.categoryID == salary.id)
    }

    @Test func manualTransactionIsConfirmed() async throws {
        let repository = FakeTransactionRepository()

        let transaction = try await addManual(repository)(
            kind: .expense, amount: 15_000, categoryID: groceries.id, walletID: nil, note: "Warung", date: Fixtures.referenceDate
        )

        #expect(transaction.status == .confirmed)
        #expect(transaction.kind == .expense)
        #expect(transaction.source == .manual)
        #expect(transaction.parseResult == .ok)
        #expect(transaction.categoryID == groceries.id)
        #expect(transaction.rawText == nil)
        #expect(await repository.all() == [transaction])
    }

    @Test func manualRejectsZeroAmount() async throws {
        let repository = FakeTransactionRepository()

        await #expect(throws: DomainError.invalidAmount) {
            try await addManual(repository)(kind: .expense, amount: 0, categoryID: groceries.id, walletID: nil, note: nil, date: Fixtures.referenceDate)
        }
        #expect(await repository.all().isEmpty)
    }

    @Test func manualRejectsCategoryOfOtherKind() async throws {
        let repository = FakeTransactionRepository()

        await #expect(throws: DomainError.categoryKindMismatch) {
            try await addManual(repository)(kind: .income, amount: 10_000, categoryID: groceries.id, walletID: nil, note: nil, date: Fixtures.referenceDate)
        }
        await #expect(throws: DomainError.notFound) {
            try await addManual(repository)(kind: .expense, amount: 10_000, categoryID: UUID(), walletID: nil, note: nil, date: Fixtures.referenceDate)
        }
        #expect(await repository.all().isEmpty)
    }

    @Test func manualIncomeStoresKindAndWallet() async throws {
        let repository = FakeTransactionRepository()
        let walletID = UUID()

        let income = try await addManual(repository)(
            kind: .income, amount: 7_500_000, categoryID: salary.id, walletID: walletID, note: nil, date: Fixtures.referenceDate
        )

        #expect(income.kind == .income)
        #expect(income.walletID == walletID)
        #expect(income.destinationWalletID == nil)
        #expect(income.categoryID == salary.id)
        #expect(income.isCounted)
        #expect(await repository.all() == [income])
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

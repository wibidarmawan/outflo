//
//  TransactionKindTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite("Transaction kinds and wallet rules")
struct TransactionKindTests {
    private let walletA = UUID()
    private let walletB = UUID()
    private let categoryC = UUID()

    @Test func countingRule() {
        #expect(TransactionFixtures.make().isCounted)
        #expect(!TransactionFixtures.make(amount: nil).isCounted)
        #expect(!TransactionFixtures.make(kind: nil).isCounted)
        let unrecognized = TransactionFixtures.make(status: .pending, parseResult: .unrecognized)
        #expect(!unrecognized.isCounted)
        let confirmed = TransactionFixtures.make(status: .confirmed, parseResult: .unrecognized)
        #expect(confirmed.isCounted)
    }

    @Test func balanceEffectPerKind() {
        let expense = TransactionFixtures.make(kind: .expense, walletID: walletA)
        #expect(expense.balanceEffect(on: walletA) == -10_000)
        let income = TransactionFixtures.make(kind: .income, walletID: walletA)
        #expect(income.balanceEffect(on: walletA) == 10_000)
        let transfer = TransactionFixtures.make(kind: .transfer, walletID: walletA, destinationWalletID: walletB)
        #expect(transfer.balanceEffect(on: walletA) == -10_000)
        #expect(transfer.balanceEffect(on: walletB) == 10_000)
        let adjustment = TransactionFixtures.make(amount: -2_500, kind: .adjustment, walletID: walletA)
        #expect(adjustment.balanceEffect(on: walletA) == -2_500)
        let otherWallet = TransactionFixtures.make(kind: .expense, walletID: walletB)
        #expect(otherWallet.balanceEffect(on: walletA) == 0)
        let uncounted = TransactionFixtures.make(amount: nil, kind: .expense, walletID: walletA)
        #expect(uncounted.balanceEffect(on: walletA) == 0)
    }

    @Test func convertingKindMovesWalletsAndClearsCategory() {
        let expenseToTransfer = TransactionFixtures.make(categoryID: categoryC, kind: .expense, walletID: walletA)
            .convertingKind(to: .transfer)
        #expect(expenseToTransfer.kind == .transfer)
        #expect(expenseToTransfer.walletID == walletA)
        #expect(expenseToTransfer.categoryID == nil)
        #expect(expenseToTransfer.destinationWalletID == nil)

        let incomeToTransfer = TransactionFixtures.make(categoryID: categoryC, kind: .income, walletID: walletA)
            .convertingKind(to: .transfer)
        #expect(incomeToTransfer.walletID == nil)
        #expect(incomeToTransfer.destinationWalletID == walletA)

        let transferToExpense = TransactionFixtures.make(kind: .transfer, walletID: walletA, destinationWalletID: walletB)
            .convertingKind(to: .expense)
        #expect(transferToExpense.walletID == walletA)
        #expect(transferToExpense.destinationWalletID == nil)

        let transferToIncome = TransactionFixtures.make(kind: .transfer, walletID: walletA, destinationWalletID: walletB)
            .convertingKind(to: .income)
        #expect(transferToIncome.walletID == walletB)
        #expect(transferToIncome.destinationWalletID == nil)

        let expenseToIncome = TransactionFixtures.make(categoryID: categoryC, kind: .expense, walletID: walletA)
            .convertingKind(to: .income)
        #expect(expenseToIncome.categoryID == nil)

        let unknownToTransfer = TransactionFixtures.make(categoryID: categoryC, kind: nil, walletID: walletA)
            .convertingKind(to: .transfer)
        #expect(unknownToTransfer.kind == .transfer)
        #expect(unknownToTransfer.walletID == walletA)
        #expect(unknownToTransfer.destinationWalletID == nil)
        #expect(unknownToTransfer.categoryID == nil)

        let unknownToExpense = TransactionFixtures.make(categoryID: categoryC, kind: nil)
            .convertingKind(to: .expense)
        #expect(unknownToExpense.kind == .expense)
        #expect(unknownToExpense.categoryID == nil)

        let sameKind = TransactionFixtures.make(categoryID: categoryC, kind: .expense, walletID: walletA)
        #expect(sameKind.convertingKind(to: .expense) == sameKind)
        #expect(sameKind.convertingKind(to: .adjustment) == sameKind)
        let adjustment = TransactionFixtures.make(kind: .adjustment, walletID: walletA)
        #expect(adjustment.convertingKind(to: .expense) == adjustment)
    }

    @Test func categoryIsClearedAlongWithGuessFlag() {
        var guessed = TransactionFixtures.make(categoryID: categoryC, kind: .expense)
        guessed.categoryGuessed = true
        #expect(guessed.convertingKind(to: .income).categoryGuessed == false)
    }

    @Test func confirmNeedsKind() {
        #expect(!TransactionFixtures.make(kind: nil).canBeConfirmed)
        #expect(TransactionFixtures.make().canBeConfirmed)
    }

    @Test func onlyAdjustmentsCannotBeEdited() {
        #expect(!TransactionFixtures.make(amount: -2_500, kind: .adjustment, walletID: walletA).canBeEdited)
        #expect(TransactionFixtures.make(kind: .expense).canBeEdited)
        #expect(TransactionFixtures.make(kind: .income).canBeEdited)
        #expect(TransactionFixtures.make(kind: .transfer, walletID: walletA, destinationWalletID: walletB).canBeEdited)
        #expect(TransactionFixtures.make(kind: nil).canBeEdited)
    }

    @Test func ownTransferCandidateNeedsExpenseWithTransferLabel() {
        #expect(TransactionFixtures.make(kind: .expense, label: " account transfer ").isOwnTransferCandidate)
        #expect(!TransactionFixtures.make(kind: .income, label: " account transfer ").isOwnTransferCandidate)
        #expect(!TransactionFixtures.make(kind: .expense, label: "Groceries").isOwnTransferCandidate)
        #expect(!TransactionFixtures.make(kind: .expense, label: nil).isOwnTransferCandidate)
    }

    @Test func presetsHaveUniqueKeysAndApps() {
        let keys = WalletPresets.all.map(\.key)
        #expect(Set(keys).count == keys.count)
        let apps = WalletPresets.all.flatMap(\.sourceAppNames)
        #expect(Set(apps).count == apps.count)
        #expect(WalletPresets.bca.sourceAppNames == ["myBCA"])
        #expect(WalletPresets.preset(key: "gopay")?.type == .ewallet)
        #expect(WalletPresets.preset(key: "nope") == nil)
    }
}

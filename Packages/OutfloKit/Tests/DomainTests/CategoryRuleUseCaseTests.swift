//
//  CategoryRuleUseCaseTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct CategoryRuleUseCaseTests {
    private typealias Fixtures = TransactionFixtures

    private let food = Domain.Category(
        name: "Food & Drinks", origin: .preset, colorKey: .orange, symbolName: "fork.knife", kind: .expense, presetKey: "food"
    )
    private let groceries = Domain.Category(
        name: "Groceries", origin: .preset, colorKey: .green, symbolName: "cart.fill", kind: .expense, presetKey: "groceries"
    )
    private let expenseOther = Domain.Category(
        name: "Other", origin: .preset, colorKey: .indigo, symbolName: "square.grid.2x2.fill", kind: .expense, presetKey: CategoryPresets.otherKey
    )
    private let salary = Domain.Category(
        name: "Salary", origin: .preset, colorKey: .green, symbolName: "banknote.fill", kind: .income, presetKey: "salary"
    )

    @Test func suggestsWhenLabeledCategoryChanges() async throws {
        let before = Fixtures.make(categoryID: groceries.id, label: "  Groceries ")
        var after = before
        after.categoryID = food.id

        let suggestion = try await SuggestCategoryRule(rules: FakeCategoryRuleRepository())(before: before, after: after)

        #expect(suggestion == CategoryRuleSuggestion(label: "Groceries", kind: .expense, categoryID: food.id))
    }

    @Test func suggestsWhenGuessIsKept() async throws {
        let before = Fixtures.make(categoryID: expenseOther.id, label: "Account Transfer", categoryGuessed: true)
        var after = before
        after.categoryGuessed = false

        let suggestion = try await SuggestCategoryRule(rules: FakeCategoryRuleRepository())(before: before, after: after)

        #expect(suggestion == CategoryRuleSuggestion(label: "Account Transfer", kind: .expense, categoryID: expenseOther.id))
    }

    @Test func noSuggestionWithoutLabelOrCategory() async throws {
        let suggest = SuggestCategoryRule(rules: FakeCategoryRuleRepository())

        let noLabelBefore = Fixtures.make(categoryID: groceries.id, label: nil)
        var noLabelAfter = noLabelBefore
        noLabelAfter.categoryID = food.id
        #expect(try await suggest(before: noLabelBefore, after: noLabelAfter) == nil)

        let blankLabelBefore = Fixtures.make(categoryID: groceries.id, label: "   ")
        var blankLabelAfter = blankLabelBefore
        blankLabelAfter.categoryID = food.id
        #expect(try await suggest(before: blankLabelBefore, after: blankLabelAfter) == nil)

        let transferBefore = Fixtures.make(categoryID: groceries.id, kind: .expense, label: "Groceries")
        let transferAfter = transferBefore.convertingKind(to: .transfer)
        #expect(try await suggest(before: transferBefore, after: transferAfter) == nil)

        let clearedBefore = Fixtures.make(categoryID: groceries.id, label: "Groceries")
        var clearedAfter = clearedBefore
        clearedAfter.categoryID = nil
        #expect(try await suggest(before: clearedBefore, after: clearedAfter) == nil)
    }

    @Test func noSuggestionWhenRuleAlreadyMapsIt() async throws {
        let existingRule = CategoryRule(label: "groceries", kind: .expense, categoryID: food.id)
        let rules = FakeCategoryRuleRepository([existingRule])
        let before = Fixtures.make(categoryID: groceries.id, label: "Groceries")
        var after = before
        after.categoryID = food.id

        let suggestion = try await SuggestCategoryRule(rules: rules)(before: before, after: after)

        #expect(suggestion == nil)
    }

    @Test func rememberOverwritesExistingRule() async throws {
        let rules = FakeCategoryRuleRepository()
        let categories = FakeCategoryRepository([food, groceries])
        let remember = RememberCategoryRule(rules: rules, categories: categories)

        let first = try await remember(CategoryRuleSuggestion(label: "groceries", kind: .expense, categoryID: food.id))
        let second = try await remember(CategoryRuleSuggestion(label: "Groceries", kind: .expense, categoryID: groceries.id))

        let stored = await rules.all()
        #expect(stored.count == 1)
        #expect(second.id == first.id)
        #expect(stored.first?.id == first.id)
        #expect(stored.first?.categoryID == groceries.id)
    }

    @Test func rememberRejectsCategoryOfOtherKind() async throws {
        let rules = FakeCategoryRuleRepository()
        let categories = FakeCategoryRepository([food, salary])
        let remember = RememberCategoryRule(rules: rules, categories: categories)

        await #expect(throws: DomainError.categoryKindMismatch) {
            try await remember(CategoryRuleSuggestion(label: "Groceries", kind: .expense, categoryID: salary.id))
        }
        await #expect(throws: DomainError.notFound) {
            try await remember(CategoryRuleSuggestion(label: "Groceries", kind: .expense, categoryID: UUID()))
        }
        #expect(await rules.all().isEmpty)
    }

    @Test func applyToPendingSkipsConfirmed() async throws {
        let pendingOther = Fixtures.make(categoryID: expenseOther.id, status: .pending, label: " groceries ", categoryGuessed: true)
        let pendingAlreadyTarget = Fixtures.make(categoryID: food.id, status: .pending, label: "Groceries", categoryGuessed: false)
        let confirmedOther = Fixtures.make(categoryID: groceries.id, status: .confirmed, label: "Groceries", categoryGuessed: false)
        let transactions = FakeTransactionRepository([pendingOther, pendingAlreadyTarget, confirmedOther])
        let suggestion = CategoryRuleSuggestion(label: "Groceries", kind: .expense, categoryID: food.id)

        let matchCount = try await CountRuleMatches(transactions: transactions)(suggestion)
        let appliedCount = try await ApplyCategoryRuleToPending(transactions: transactions)(suggestion)

        #expect(matchCount == 1)
        #expect(appliedCount == 1)
        #expect(await transactions.saveAllCount == 1)
        #expect(await transactions.saveCount == 0)

        let updatedPending = try #require(await transactions.transaction(id: pendingOther.id))
        #expect(updatedPending.categoryID == food.id)
        #expect(updatedPending.categoryGuessed == false)

        let untouchedConfirmed = try #require(await transactions.transaction(id: confirmedOther.id))
        #expect(untouchedConfirmed.categoryID == groceries.id)
    }

    @Test func noSuggestionWhenGuessIsKeptUntouched() async throws {
        let before = Fixtures.make(categoryID: expenseOther.id, label: "Kopi Kenangan", categoryGuessed: true)
        var after = before
        after.note = "Coffee"

        let suggestion = try await SuggestCategoryRule(rules: FakeCategoryRuleRepository())(before: before, after: after)

        #expect(suggestion == nil)
    }

    @Test func applyToPendingClearsGuessesAlreadyInTarget() async throws {
        let guessedInOther = Fixtures.make(categoryID: expenseOther.id, status: .pending, label: "Alfamart", categoryGuessed: true)
        let transactions = FakeTransactionRepository([guessedInOther])
        let suggestion = CategoryRuleSuggestion(label: "Alfamart", kind: .expense, categoryID: expenseOther.id)

        let matchCount = try await CountRuleMatches(transactions: transactions)(suggestion)
        let appliedCount = try await ApplyCategoryRuleToPending(transactions: transactions)(suggestion)

        #expect(matchCount == 1)
        #expect(appliedCount == 1)
        let updated = try #require(await transactions.transaction(id: guessedInOther.id))
        #expect(updated.categoryID == expenseOther.id)
        #expect(updated.categoryGuessed == false)
    }

    @Test func getRulesSortsByLabelAndDeleteRemoves() async throws {
        let zRule = CategoryRule(label: "Zara", kind: .expense, categoryID: food.id)
        let aRule = CategoryRule(label: "Alfamart", kind: .expense, categoryID: groceries.id)
        let rules = FakeCategoryRuleRepository([zRule, aRule])

        let listed = try await GetCategoryRules(rules: rules)()
        #expect(listed.map(\.id) == [aRule.id, zRule.id])

        try await DeleteCategoryRule(rules: rules)(id: aRule.id)
        #expect(try await GetCategoryRules(rules: rules)().map(\.id) == [zRule.id])
    }
}

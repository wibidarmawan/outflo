//
//  ReadReceiptTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct ReadReceiptTests {
    private static let now = TransactionFixtures.jakarta(2026, 12, 21, 20, 0)
    private static let emptySuggestion = ReceiptSuggestion(amount: nil, store: nil, date: now, categoryID: nil)
    private static let store = "WARUNG BU TINI"

    private let firstPage = Data([1])
    private let secondPage = Data([2])
    private let categories = TransactionFixtures.presetCategories(CategoryPresets.defaultSelection)

    private func category(_ presetKey: String, kind: CategoryKind) throws -> Domain.Category {
        try #require(categories.first { $0.kind == kind && $0.presetKey == presetKey })
    }

    private func readReceipt(
        _ rowsByImage: [Data: [String]],
        rules: any CategoryRuleRepository = FakeCategoryRuleRepository()
    ) -> ReadReceipt {
        ReadReceipt(
            recognizer: FakeReceiptTextRecognizer(rowsByImage: rowsByImage),
            extract: ExtractReceipt(calendar: TransactionFixtures.jakartaCalendar, now: { Self.now }),
            categories: FakeCategoryRepository(categories),
            rules: rules
        )
    }

    // MARK: - Pages

    @Test func joinsPagesInOrder() async {
        // Both pages start with a name, so only the first one may become the store.
        let read = readReceipt([firstPage: [Self.store], secondPage: ["TERIMA KASIH", "TOTAL 45.000"]])
        let suggestion = await read(images: [firstPage, secondPage])
        #expect(suggestion.store == Self.store)
        #expect(suggestion.amount == 45_000)
    }

    @Test func unreadablePageKeepsTheOthers() async {
        let read = readReceipt([secondPage: [Self.store, "TOTAL 45.000"]])
        #expect(await read(images: [firstPage, secondPage]).amount == 45_000)
    }

    @Test func noTextGivesEmptySuggestion() async {
        #expect(await readReceipt([firstPage: []])(images: [firstPage]) == Self.emptySuggestion)
    }

    @Test func recognizerFailureGivesEmptySuggestion() async {
        #expect(await readReceipt([:])(images: [firstPage]) == Self.emptySuggestion)
    }

    // MARK: - Category

    @Test func usesLearnedRule() async throws {
        let food = try category("food", kind: .expense)
        let rules = FakeCategoryRuleRepository([
            CategoryRule(label: "Warung Bu Tini", kind: .expense, categoryID: food.id),
        ])
        let read = readReceipt([firstPage: [Self.store, "TOTAL 45.000"]], rules: rules)
        #expect(await read(images: [firstPage]).categoryID == food.id)
    }

    @Test func unknownStoreLeavesCategoryEmpty() async throws {
        _ = try category(CategoryPresets.otherKey, kind: .expense)
        let read = readReceipt([firstPage: [Self.store, "TOTAL 45.000"]])
        #expect(await read(images: [firstPage]).categoryID == nil)
    }

    @Test func incomeRuleIsIgnored() async throws {
        let salary = try category("salary", kind: .income)
        let rules = FakeCategoryRuleRepository([
            CategoryRule(label: Self.store, kind: .income, categoryID: salary.id),
        ])
        let read = readReceipt([firstPage: [Self.store]], rules: rules)
        #expect(await read(images: [firstPage]).categoryID == nil)
    }

    @Test func ruleForDeletedCategoryIsIgnored() async {
        let rules = FakeCategoryRuleRepository([
            CategoryRule(label: Self.store, kind: .expense, categoryID: UUID()),
        ])
        let read = readReceipt([firstPage: [Self.store]], rules: rules)
        #expect(await read(images: [firstPage]).categoryID == nil)
    }

    @Test func failedRuleLookupKeepsAmount() async {
        let read = readReceipt(
            [firstPage: [Self.store, "TOTAL 45.000"]],
            rules: FailingCategoryRuleRepository()
        )
        let suggestion = await read(images: [firstPage])
        #expect(suggestion.amount == 45_000)
        #expect(suggestion.categoryID == nil)
    }
}

//
//  FilterByCategoryTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 29/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct FilterByCategoryTests {
    // MARK: - Fixtures

    private typealias Fixtures = TransactionFixtures
    private let food = Domain.Category(name: "Food", origin: .user, colorKey: .orange, symbolName: "fork.knife")
    private let groceries = Domain.Category(name: "Groceries", origin: .user, colorKey: .green, symbolName: "cart.fill")
    private let shopping = Domain.Category(name: "Shopping", origin: .user, colorKey: .pink, symbolName: "bag.fill")
    private let transport = Domain.Category(name: "Transport", origin: .user, colorKey: .blue, symbolName: "car.fill")

    private var day: [Transaction] {
        [
            Fixtures.make(amount: 16_000, categoryID: food.id),
            Fixtures.make(amount: 9_000, categoryID: groceries.id),
            Fixtures.make(amount: 29_900, categoryID: groceries.id),
            Fixtures.make(amount: 22_000, categoryID: food.id),
            Fixtures.make(amount: 150_000, categoryID: shopping.id),
            Fixtures.make(amount: 25_000, categoryID: food.id),
        ]
    }

    private func filter(_ transactions: [Transaction], hiding hidden: Set<UUID?> = []) -> CategoryFilterResult {
        FilterByCategory()(transactions, categories: [food, groceries, shopping, transport], hiding: hidden)
    }

    // MARK: - Tests

    @Test func hidingNothingKeepsEverything() {
        let transactions = day

        let result = filter(transactions)

        #expect(result.transactions == transactions)
        #expect(result.total == 251_900)
    }

    @Test func hidingACategoryLeavesItOutOfTheTotal() {
        let result = filter(day, hiding: [shopping.id])

        #expect(result.transactions.map(\.amount) == [16_000, 9_000, 29_900, 22_000, 25_000])
        #expect(result.total == 101_900)
    }

    @Test func categoriesKeepHiddenOnesHighestFirst() {
        let result = filter(day, hiding: [shopping.id])

        #expect(result.categories.map(\.category) == [shopping, food, groceries])
        #expect(result.categories.map(\.total) == [150_000, 63_000, 38_900])
    }

    @Test func hidingEveryCategoryLeavesNothing() {
        let result = filter(day, hiding: [food.id, groceries.id, shopping.id])

        #expect(result.transactions.isEmpty)
        #expect(result.total == 0)
        #expect(result.categories.count == 3)
    }

    @Test func deletedAndMissingCategoriesShareOneEntry() {
        let transactions = [
            Fixtures.make(amount: 1_000, categoryID: nil),
            Fixtures.make(amount: 2_000, categoryID: UUID()),
            Fixtures.make(amount: 4_000, categoryID: food.id),
        ]

        let everything = filter(transactions)
        let withoutUncategorized = filter(transactions, hiding: [nil])

        #expect(everything.categories.map(\.category) == [food, nil])
        #expect(everything.categories.map(\.total) == [4_000, 3_000])
        #expect(withoutUncategorized.transactions.map(\.amount) == [4_000])
    }

    @Test func aCategoryThatIsNotHiddenShows() {
        let newcomer = Fixtures.make(amount: 35_000, categoryID: transport.id)

        let result = filter(day + [newcomer], hiding: [shopping.id])

        #expect(result.transactions.contains(newcomer))
        #expect(result.total == 136_900)
    }

    @Test func noTransactionsGiveAnEmptyResult() {
        let result = filter([])

        #expect(result.transactions.isEmpty)
        #expect(result.total == 0)
        #expect(result.categories.isEmpty)
    }
}

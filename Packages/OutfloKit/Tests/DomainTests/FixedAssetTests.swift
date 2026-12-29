//
//  FixedAssetTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct FixedAssetTests {
    // MARK: - Fixtures

    private static let now = TransactionFixtures.jakarta(2026, 12, 25, 9)

    private let calendar = TransactionFixtures.jakartaCalendar

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        TransactionFixtures.jakarta(year, month, day, hour)
    }

    private func make(
        name: String = "Motor",
        value: Decimal = 15_000_000,
        purchasePrice: Decimal? = nil,
        createdAt: Date = TransactionFixtures.referenceDate
    ) -> FixedAsset {
        FixedAsset(
            name: name,
            value: value,
            valueDate: date(2026, 12, 1),
            purchasePrice: purchasePrice,
            createdAt: createdAt
        )
    }

    private func makeDraft(
        name: String = "Motor",
        value: Decimal = 15_000_000,
        valueDate: Date = Self.now,
        purchasePrice: Decimal? = nil
    ) -> FixedAssetDraft {
        FixedAssetDraft(name: name, value: value, valueDate: valueDate, purchasePrice: purchasePrice)
    }

    /// Each draft that can't be stored, with the reason.
    private var badDrafts: [(draft: FixedAssetDraft, error: DomainError)] {
        [
            (makeDraft(name: " \n"), .missingName),
            (makeDraft(value: 0), .invalidAmount),
            (makeDraft(value: -1), .invalidAmount),
            (makeDraft(purchasePrice: 0), .invalidAmount),
            (makeDraft(purchasePrice: -1), .invalidAmount),
            (makeDraft(valueDate: date(2026, 12, 26, hour: 0)), .invalidDate),
        ]
    }

    private func add(_ repository: FakeFixedAssetRepository) -> AddFixedAsset {
        AddFixedAsset(fixedAssets: repository, calendar: calendar, now: { Self.now })
    }

    private func update(_ repository: FakeFixedAssetRepository) -> UpdateFixedAsset {
        UpdateFixedAsset(fixedAssets: repository, calendar: calendar, now: { Self.now })
    }

    // MARK: - Overview

    @Test func overviewSortsByValue() async throws {
        let bike = make(name: "sepeda", value: 3_000_000)
        let camera = make(name: "Kamera", value: 3_000_000)
        let house = make(name: "Rumah", value: 850_000_000)
        let laptop = make(name: "Laptop", value: 9_000_000)

        let result = try await GetFixedAssets(fixedAssets: FakeFixedAssetRepository([bike, laptop, camera, house]))()

        #expect(result.assets.map(\.name) == ["Rumah", "Laptop", "Kamera", "sepeda"])
        #expect(result.total == 865_000_000)
        #expect(!result.isEmpty)
    }

    /// Two laptops worth the same.
    @Test func twinsKeepTheOrderTheyWereAddedIn() async throws {
        let first = make(createdAt: date(2026, 12, 1))
        let second = make(createdAt: date(2026, 12, 2))

        for stored in [[first, second], [second, first]] {
            let result = try await GetFixedAssets(fixedAssets: FakeFixedAssetRepository(stored))()
            #expect(result.assets.map(\.id) == [first.id, second.id])
        }
    }

    @Test func overviewIsEmptyWithoutAssets() async throws {
        let nothing = try await GetFixedAssets(fixedAssets: FakeFixedAssetRepository())()
        #expect(nothing == .empty)
        #expect(nothing.isEmpty)
    }

    // MARK: - Add

    @Test func addStoresATrimmedNameAndNoon() async throws {
        let repository = FakeFixedAssetRepository()

        let bought = try await add(repository)(
            makeDraft(name: "  Motor ", valueDate: date(2026, 12, 1, hour: 21), purchasePrice: 19_500_000)
        )
        // Later than now, but still today.
        let given = try await add(repository)(makeDraft(name: "Laptop\n", valueDate: date(2026, 12, 25, hour: 23)))

        #expect(bought.name == "Motor")
        #expect(bought.value == 15_000_000)
        #expect(bought.valueDate == date(2026, 12, 1))
        #expect(bought.purchasePrice == 19_500_000)
        #expect(bought.createdAt == Self.now)
        #expect(given.name == "Laptop")
        #expect(given.valueDate == date(2026, 12, 25))
        #expect(given.purchasePrice == nil)
        #expect(await repository.all() == [bought, given])
    }

    @Test func rejectsBadDrafts() async throws {
        let stored = make()
        let repository = FakeFixedAssetRepository([stored])

        for (draft, error) in badDrafts {
            await #expect(throws: error) { try await add(repository)(draft) }
            await #expect(throws: error) { try await update(repository)(id: stored.id, draft: draft) }
        }
        #expect(await repository.all() == [stored])
    }

    // MARK: - Update

    /// Choosing today for a new value is up to the form, so nothing here may move the date.
    @Test func updateStoresExactlyTheDraft() async throws {
        let stored = make(purchasePrice: 19_500_000)
        let repository = FakeFixedAssetRepository([stored])

        let updated = try await update(repository)(
            id: stored.id,
            draft: makeDraft(name: " Motor lama ", value: 14_500_000, valueDate: date(2026, 12, 1, hour: 23))
        )

        #expect(updated.id == stored.id)
        #expect(updated.name == "Motor lama")
        #expect(updated.value == 14_500_000)
        #expect(updated.valueDate == date(2026, 12, 1))
        #expect(updated.purchasePrice == nil)
        #expect(updated.createdAt == stored.createdAt)
        #expect(await repository.all() == [updated])
        await #expect(throws: DomainError.notFound) {
            try await update(repository)(id: UUID(), draft: makeDraft())
        }
    }

    // MARK: - Delete

    @Test func deleteRemovesOnlyThatAsset() async throws {
        let stored = make()
        let other = make(name: "Laptop")
        let repository = FakeFixedAssetRepository([stored, other])

        try await DeleteFixedAsset(fixedAssets: repository)(id: stored.id)
        try await DeleteFixedAsset(fixedAssets: repository)(id: UUID())

        #expect(await repository.all() == [other])
    }

    // MARK: - Everything else

    @Test func fixedAssetsLeaveEverythingElseAlone() async throws {
        let today = Self.now
        let wallet = Wallet(
            name: "BCA",
            type: .bank,
            colorKey: .blue,
            symbolName: "building.columns.fill",
            openingBalance: 5_000_000,
            balanceStartDate: date(2026, 12, 1)
        )
        let spending = TransactionFixtures.make(amount: 75_000, date: date(2026, 12, 10), walletID: wallet.id)
        let transactions = FakeTransactionRepository([spending])
        let getBalances = GetWalletBalances(wallets: FakeWalletRepository([wallet]), transactions: transactions)
        let getSummary = GetMonthlySummary(
            transactions: transactions,
            categories: FakeCategoryRepository(),
            calendar: calendar,
            now: { today }
        )
        let debt = Debt(
            name: "Bank",
            remainingAmount: 1_000_000,
            dueDate: today,
            dueDay: 25,
            repeatsMonthly: false,
            createdAt: today
        )
        let getDebts = GetDebts(debts: FakeDebtRepository([debt]), calendar: calendar)
        let budi = MoneyOwed(name: "Budi", remainingAmount: 500_000, createdAt: today)
        let getMoneyOwed = GetMoneyOwed(moneyOwed: FakeMoneyOwedRepository([budi]), transactions: FakeTransactionRepository(), calendar: calendar)
        let balancesBefore = try await getBalances()
        let summaryBefore = try await getSummary(monthContaining: today, kind: .expense)
        let debtsBefore = try await getDebts()
        let moneyOwedBefore = try await getMoneyOwed()

        let repository = FakeFixedAssetRepository()
        let added = try await add(repository)(makeDraft(purchasePrice: 19_500_000))
        _ = try await update(repository)(id: added.id, draft: makeDraft(value: 14_000_000))

        #expect(try await getBalances() == balancesBefore)
        #expect(try await getSummary(monthContaining: today, kind: .expense) == summaryBefore)
        #expect(try await getDebts() == debtsBefore)
        #expect(try await getMoneyOwed() == moneyOwedBefore)
    }
}

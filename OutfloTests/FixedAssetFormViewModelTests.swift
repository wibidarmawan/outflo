//
//  FixedAssetFormViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

/// Today is 25 December 2026, 9:00 in Jakarta.
@MainActor
@Suite struct FixedAssetFormViewModelTests {
    // MARK: - Fixtures

    private let container: AppContainer
    private let calendar: Calendar

    init() throws {
        var jakarta = Calendar(identifier: .gregorian)
        jakarta.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
        calendar = jakarta
        let fixedNow = try #require(jakarta.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 9)))
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(
            store: try OutfloStore.makeContainer(inMemory: true),
            defaults: defaults,
            calendar: jakarta,
            now: { fixedNow }
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    /// A stored motorcycle of 15,000,000, valued on 1 December unless said otherwise.
    private func stored(purchasePrice: Decimal? = nil, valueDate: Date? = nil) async throws -> FixedAsset {
        try await container.addFixedAsset(FixedAssetDraft(
            name: "Motor",
            value: 15_000_000,
            valueDate: valueDate ?? date(2026, 12, 1),
            purchasePrice: purchasePrice
        ))
    }

    private func makeForm(_ asset: FixedAsset?, language: AppLanguage = .english) -> FixedAssetFormViewModel {
        container.makeFixedAssetFormViewModel(asset: asset, language: language)
    }

    private func isShowing(_ form: FixedAssetFormViewModel, _ day: Date) -> Bool {
        calendar.isDate(form.valueDate, inSameDayAs: day)
    }

    private func onlyStoredAsset() async throws -> FixedAsset {
        let assets = try await container.getFixedAssets().assets
        #expect(assets.count == 1)
        return try #require(assets.first)
    }

    // MARK: - New asset

    @Test func newAssetNeedsANameAndAValue() async throws {
        let form = makeForm(nil)
        #expect(!form.canSave)
        #expect(try isShowing(form, date(2026, 12, 25)))

        form.name = "Motor"
        #expect(!form.canSave)
        form.valueText = "0"
        #expect(!form.canSave)
        form.valueText = "15,000,000"
        #expect(form.canSave)
        #expect(try isShowing(form, date(2026, 12, 25)))
        form.name = "  "
        #expect(!form.canSave)
        form.name = "Motor"

        #expect(try await form.save())

        let added = try await onlyStoredAsset()
        #expect(added.name == "Motor")
        #expect(added.value == 15_000_000)
        #expect(try added.valueDate == date(2026, 12, 25))
        #expect(added.purchasePrice == nil)
    }

    @Test func newAssetCanHaveAnOlderValue() async throws {
        let form = makeForm(nil)
        form.valueDate = try date(2026, 12, 10)
        form.name = "Motor"
        form.valueText = "15,000,000"
        form.purchasePriceText = "19,500,000"
        #expect(try isShowing(form, date(2026, 12, 10)))

        #expect(try await form.save())

        let added = try await onlyStoredAsset()
        #expect(try added.valueDate == date(2026, 12, 10))
        #expect(added.purchasePrice == 19_500_000)
    }

    @Test func savingTwiceStoresOneAsset() async throws {
        let form = makeForm(nil)
        form.name = "Motor"
        form.valueText = "15,000,000"

        async let first = form.save()
        async let second = form.save()
        let results = try await [first, second]

        #expect(results.count(where: { $0 }) == 1)
        #expect(try await container.getFixedAssets().assets.count == 1)
    }

    // MARK: - Value date

    @Test func newValueIsAValueOfToday() async throws {
        let form = makeForm(try await stored())
        #expect(try isShowing(form, date(2026, 12, 1)))

        form.valueText = "14,500,000"
        #expect(try isShowing(form, date(2026, 12, 25)))
        // Emptied to retype: the date must not flip back and forth.
        form.valueText = ""
        #expect(try isShowing(form, date(2026, 12, 25)))
        form.valueText = "15,000,000"
        #expect(try isShowing(form, date(2026, 12, 1)))
        #expect(!form.canSave)

        form.valueText = "14,500,000"
        #expect(try await form.save())
        let updated = try await onlyStoredAsset()
        #expect(updated.value == 14_500_000)
        #expect(try updated.valueDate == date(2026, 12, 25))
    }

    @Test func aPickedDateStays() async throws {
        let form = makeForm(try await stored())

        form.valueDate = try date(2026, 12, 10)
        form.valueText = "14,500,000"
        #expect(try isShowing(form, date(2026, 12, 10)))
        form.valueText = "15,000,000"
        #expect(try isShowing(form, date(2026, 12, 10)))

        form.valueText = "14,000,000"
        #expect(try await form.save())
        #expect(try await onlyStoredAsset().valueDate == date(2026, 12, 10))
    }

    /// The card would otherwise claim that an old value is fresh.
    @Test func renamingKeepsTheDate() async throws {
        let form = makeForm(try await stored())
        form.name = "Motor lama"
        form.purchasePriceText = "19,500,000"
        #expect(try isShowing(form, date(2026, 12, 1)))

        #expect(try await form.save())

        let updated = try await onlyStoredAsset()
        #expect(updated.name == "Motor lama")
        #expect(updated.purchasePrice == 19_500_000)
        #expect(try updated.valueDate == date(2026, 12, 1))
    }

    /// The field shows two decimals, so what it holds is not exactly the stored value.
    @Test func renamingKeepsTheDateOfAValueWithMoreDecimals() async throws {
        let value = try #require(Decimal(string: "15000000.125"))
        let asset = try await container.addFixedAsset(FixedAssetDraft(
            name: "Motor",
            value: value,
            valueDate: date(2026, 12, 1),
            purchasePrice: nil
        ))
        let form = makeForm(asset)
        form.name = "Motor lama"

        #expect(try await form.save())

        #expect(try await onlyStoredAsset().valueDate == date(2026, 12, 1))
    }

    @Test func sameValueCanBeConfirmed() async throws {
        let form = makeForm(try await stored())
        #expect(!form.canSave)

        form.valueDate = try date(2026, 12, 25, hour: 23)
        #expect(form.canSave)

        #expect(try await form.save())
        let updated = try await onlyStoredAsset()
        #expect(updated.value == 15_000_000)
        #expect(try updated.valueDate == date(2026, 12, 25))
    }

    /// Stored at 12:00, which is still ahead at 9:00.
    @Test func aValueOfTodayIsWithinThePicker() async throws {
        let form = makeForm(try await stored(valueDate: date(2026, 12, 25)))
        #expect(form.valueDate <= form.latestValueDate)
        #expect(try calendar.isDate(form.latestValueDate, inSameDayAs: date(2026, 12, 25)))

        form.valueDate = try date(2026, 12, 25, hour: 9)
        #expect(!form.canSave)
    }

    // MARK: - Editing

    @Test func editingStartsFilledInAndUnchanged() async throws {
        let form = makeForm(try await stored(purchasePrice: 19_500_000), language: .indonesian)
        #expect(form.name == "Motor")
        #expect(form.valueText == "15.000.000")
        #expect(form.purchasePriceText == "19.500.000")
        #expect(!form.canSave)

        form.valueText = ""
        #expect(!form.canSave)
        form.valueText = "0"
        #expect(!form.canSave)
    }

    /// In English "1,5" is a misplaced separator; saving would otherwise drop the purchase price.
    @Test(arguments: ["1,5", "0"])
    func anInvalidPurchasePriceDisablesSave(_ text: String) async throws {
        let form = makeForm(try await stored())
        form.name = "Motor lama"
        #expect(form.canSave)

        form.purchasePriceText = text
        #expect(!form.canSave)
    }

    @Test func thePurchasePriceCanBeRemoved() async throws {
        let form = makeForm(try await stored(purchasePrice: 19_500_000))
        form.purchasePriceText = ""

        #expect(try await form.save())

        #expect(try await onlyStoredAsset().purchasePrice == nil)
    }

    // MARK: - Delete

    @Test func deleteRemovesTheAsset() async throws {
        let form = makeForm(try await stored())

        try await form.delete()

        #expect(try await container.getFixedAssets().isEmpty)
    }
}

//
//  MoneyOwedFormViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct MoneyOwedFormViewModelTests {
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

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    /// A stored 500,000 from Budi.
    private func stored(due: Date? = nil) async throws -> MoneyOwed {
        try await container.addMoneyOwed(MoneyOwedDraft(name: "Budi", remainingAmount: 500_000, dueDate: due))
    }

    private func settled() async throws -> MoneyOwed {
        let moneyOwed = try await stored()
        return try await container.recordMoneyReceived(id: moneyOwed.id, amount: 500_000)
    }

    private func makeForm(_ moneyOwed: MoneyOwed?, language: AppLanguage = .english) -> MoneyOwedFormViewModel {
        container.makeMoneyOwedFormViewModel(moneyOwed: moneyOwed, language: language)
    }

    // MARK: - New item

    @Test func newItemNeedsANameAndAnAmount() async throws {
        let form = makeForm(nil)
        #expect(!form.canSave)
        #expect(!form.canRecordReceipt)
        #expect(!form.hasDueDate)

        form.name = "Budi"
        #expect(!form.canSave)
        form.amountText = "0"
        #expect(!form.canSave)
        form.amountText = "500,000"
        #expect(form.canSave)
        form.name = "  "
        #expect(!form.canSave)
        form.name = "Budi"

        #expect(try await form.save())

        let added = try #require(try await container.getMoneyOwed().active.first)
        #expect(added.name == "Budi")
        #expect(added.remainingAmount == 500_000)
        #expect(added.dueDate == nil)
    }

    @Test func turningTheDateOnStartsOneMonthFromNow() async throws {
        let form = makeForm(nil)
        form.name = "Budi"
        form.amountText = "500,000"
        form.hasDueDate = true
        #expect(try calendar.isDate(form.dueDate, inSameDayAs: date(2027, 1, 25)))

        #expect(try await form.save())

        #expect(try await container.getMoneyOwed().active.first?.dueDate == date(2027, 1, 25))
    }

    @Test func savingTwiceStoresOneItem() async throws {
        let form = makeForm(nil)
        form.name = "Budi"
        form.amountText = "500,000"

        async let first = form.save()
        async let second = form.save()
        let results = try await [first, second]

        #expect(results.count(where: { $0 }) == 1)
        #expect(try await container.getMoneyOwed().active.count == 1)
    }

    // MARK: - Editing

    @Test func editingStartsFilledInAndUnchanged() async throws {
        let form = makeForm(try await stored(due: date(2027, 1, 10)), language: .indonesian)
        #expect(form.name == "Budi")
        #expect(form.amountText == "500.000")
        #expect(form.hasDueDate)
        #expect(!form.canSave)
        #expect(form.canRecordReceipt)

        form.name = "Sari"
        #expect(form.canSave)
        #expect(!form.canRecordReceipt)

        form.name = "Budi"
        form.dueDate = try date(2027, 1, 10).addingTimeInterval(3_600)
        #expect(!form.canSave)
        #expect(form.canRecordReceipt)

        form.dueDate = try date(2027, 1, 11)
        #expect(form.canSave)

        form.amountText = ""
        #expect(!form.canSave)
        #expect(!form.canRecordReceipt)
    }

    @Test func turningTheDateOnAndOffAgainIsNoChange() async throws {
        let form = makeForm(try await stored())
        form.hasDueDate = true
        #expect(form.canSave)
        #expect(!form.canRecordReceipt)

        form.hasDueDate = false
        #expect(!form.canSave)
        #expect(form.canRecordReceipt)
    }

    @Test func theDateCanBeRemoved() async throws {
        let form = makeForm(try await stored(due: date(2027, 1, 10)))
        form.hasDueDate = false

        #expect(try await form.save())

        let updated = try #require(try await container.getMoneyOwed().active.first)
        #expect(updated.dueDate == nil)
    }

    @Test func settledItemStartsEmptyAndCanBeRenamedOrReopened() async throws {
        let renaming = makeForm(try await settled())
        #expect(renaming.amountText.isEmpty)
        #expect(!renaming.canSave)
        #expect(!renaming.canRecordReceipt)

        renaming.name = "Sari"
        #expect(try await renaming.save())
        let renamed = try #require(try await container.getMoneyOwed().settled.first)
        #expect(renamed.name == "Sari")

        let reopening = makeForm(renamed)
        reopening.amountText = "200,000"
        #expect(try await reopening.save())
        #expect(try await container.getMoneyOwed().total == 200_000)
    }

    // MARK: - Delete

    @Test func deleteRemovesTheItem() async throws {
        let form = makeForm(try await stored())

        try await form.delete()

        #expect(try await container.getMoneyOwed().isEmpty)
    }
}

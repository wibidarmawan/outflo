//
//  MoneyReceivedViewModelTests.swift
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
@Suite struct MoneyReceivedViewModelTests {
    // MARK: - Fixtures

    private let container: AppContainer

    init() throws {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        container = AppContainer(store: try OutfloStore.makeContainer(inMemory: true), defaults: defaults)
    }

    /// The receipt of a stored 500,000 from Budi.
    private func makeReceipt(due: Date? = nil, language: AppLanguage = .english) async throws -> MoneyReceivedViewModel {
        let moneyOwed = try await container.addMoneyOwed(
            MoneyOwedDraft(name: "Budi", remainingAmount: 500_000, dueDate: due)
        )
        return container.makeMoneyReceivedViewModel(moneyOwed: moneyOwed, language: language)
    }

    // MARK: - Tests

    @Test func startsWithEverythingLeft() async throws {
        let receipt = try await makeReceipt(language: .indonesian)
        #expect(receipt.amountText == "500.000")
        #expect(receipt.result?.isSettled == true)
        #expect(receipt.canSave)
    }

    @Test func partKeepsTheDate() async throws {
        let receipt = try await makeReceipt(due: Date(timeIntervalSince1970: 1_797_000_000))
        receipt.amountText = "200,000"
        #expect(receipt.result?.remainingAmount == 300_000)

        #expect(try await receipt.save())

        let left = try #require(try await container.getMoneyOwed().active.first)
        #expect(left.remainingAmount == 300_000)
        #expect(left.dueDate == receipt.moneyOwed.dueDate)
    }

    @Test func tooMuchCanNotBeSaved() async throws {
        let receipt = try await makeReceipt()
        receipt.amountText = "500,001"
        #expect(receipt.exceedsRemaining)
        #expect(receipt.result == nil)
        #expect(!receipt.canSave)

        for text in ["", "0"] {
            receipt.amountText = text
            #expect(!receipt.exceedsRemaining)
            #expect(!receipt.canSave)
        }
    }

    @Test func savingTwiceRecordsOneReceipt() async throws {
        let receipt = try await makeReceipt()
        receipt.amountText = "200,000"

        async let first = receipt.save()
        async let second = receipt.save()
        let results = try await [first, second]
        // A third tap can land while the sheet is closing.
        let third = try await receipt.save()

        #expect(results.count(where: { $0 }) == 1)
        #expect(!third)
        #expect(try await container.getMoneyOwed().total == 300_000)
    }
}

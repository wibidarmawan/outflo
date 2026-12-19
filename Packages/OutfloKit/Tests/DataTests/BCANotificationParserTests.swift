//
//  BCANotificationParserTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Testing
@testable import Data

@Suite struct BCANotificationParserTests {
    private let parser = BCANotificationParser()

    private func decimal(_ text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? -1
    }

    @Test func parsesAllSevenRealSamples() {
        let samples: [(body: String, amount: Decimal, category: String)] = [
            ("You spent IDR 31,000.00 at Food & Beverage.", 31_000, "Food & Beverage"),
            ("You spent IDR 50,000.00 at Transportation.", 50_000, "Transportation"),
            ("You spent IDR 10,900.00 at Groceries.", 10_900, "Groceries"),
            ("You spent IDR 7,500.00 at Groceries.", 7_500, "Groceries"),
            ("You spent IDR 50,000.00 at Utilities.", 50_000, "Utilities"),
            ("You spent IDR 312,400.00 at Business Expense.", 312_400, "Business Expense"),
            ("You spent IDR 36,600.00 at Groceries.", 36_600, "Groceries"),
        ]
        for sample in samples {
            #expect(parser.parse(body: sample.body) == .transaction(kind: .expense, amount: sample.amount, label: sample.category))
        }
    }

    @Test(arguments: [
        ("IDR 1,250,000.00", "1250000"),
        ("IDR 500.00", "500"),
        ("IDR 50,000", "50000"),
        ("IDR 7,500.50", "7500.5"),
    ])
    func parsesAmountShapes(amountText: String, expected: String) {
        let outcome = parser.parse(body: "You spent \(amountText) at Groceries.")
        #expect(outcome == .transaction(kind: .expense, amount: decimal(expected), label: "Groceries"))
    }

    @Test func trimsWhitespaceAndNewlines() {
        let outcome = parser.parse(body: "  You spent IDR 31,000.00 at Food & Beverage.\n")
        #expect(outcome == .transaction(kind: .expense, amount: 31_000, label: "Food & Beverage"))
    }

    @Test func acceptsMissingTrailingPeriod() {
        let outcome = parser.parse(body: "You spent IDR 50,000.00 at Transportation")
        #expect(outcome == .transaction(kind: .expense, amount: 50_000, label: "Transportation"))
    }

    @Test func keepsAmpersandInCategory() {
        let outcome = parser.parse(body: "You spent IDR 12,000.00 at Health & Beauty.")
        #expect(outcome == .transaction(kind: .expense, amount: 12_000, label: "Health & Beauty"))
    }

    @Test func parsesIncome() {
        let outcome = parser.parse(body: "You received IDR 11,000,000.00 from **PAY **BIT.")
        #expect(outcome == .transaction(kind: .income, amount: 11_000_000, label: "**PAY **BIT"))
    }

    @Test func parsesIncomeWithoutPeriodAndWithWhitespace() {
        let outcome = parser.parse(body: "  You received IDR 500.50 from Budi\n")
        #expect(outcome == .transaction(kind: .income, amount: decimal("500.5"), label: "Budi"))
    }

    @Test func unrecognizedText() {
        #expect(parser.parse(body: "Kamu belanja Rp 50.000") == .unrecognized)
        #expect(parser.parse(body: "") == .unrecognized)
    }

    @Test func containsAmountDetectsMarkers() {
        #expect(parser.containsAmount("Rp 50.000"))
        #expect(parser.containsAmount("IDR 1"))
        #expect(parser.containsAmount("Your OTP is 123456") == false)
    }
}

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
            ("You spent IDR 10.00 at Account Transfer.", 10, "Account Transfer"),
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

    @Test func parsesRealIncomeWithCategoryTail() {
        let first = parser.parse(body: "You received IDR 50.00 from CHRI***NE ANAS**SY at Account Transfer category.")
        #expect(first == .transaction(kind: .income, amount: 50, label: "CHRI***NE ANAS**SY", sourceCategory: "Account Transfer"))

        let second = parser.parse(body: "You received IDR 100.00 from CHRI***NE ANAS**SY at Account Transfer category.")
        #expect(second == .transaction(kind: .income, amount: 100, label: "CHRI***NE ANAS**SY", sourceCategory: "Account Transfer"))
    }

    @Test func parsesIncomeWithoutCategoryTail() {
        let outcome = parser.parse(body: "You received IDR 11,000,000.00 from **PAY **BIT.")
        #expect(outcome == .transaction(kind: .income, amount: 11_000_000, label: "**PAY **BIT", sourceCategory: nil))
    }

    @Test func parsesIncomeWithoutPeriodAndWithWhitespace() {
        let outcome = parser.parse(body: "  You received IDR 500.50 from Budi\n")
        #expect(outcome == .transaction(kind: .income, amount: decimal("500.5"), label: "Budi"))
    }

    @Test func recognizesOnlyTheFinancialDiaryTitle() {
        #expect(parser.appName == "myBCA")
        #expect(parser.recognizes(title: "Financial Diary"))
        #expect(!parser.recognizes(title: "financial diary"))
        #expect(!parser.recognizes(title: "GoPay"))
        #expect(!parser.recognizes(title: ""))
    }

    @Test func unrecognizedText() {
        #expect(parser.parse(body: "Kamu belanja Rp 50.000") == .unrecognized)
        #expect(parser.parse(body: "") == .unrecognized)
    }
}

//
//  MoneyFormatterTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

/// Pins the amount styles without "Rp" and the compact ones of the calendar and donut.
@MainActor
@Suite struct MoneyFormatterTests {
    @Test func compactCellRoundsThousands() {
        #expect(MoneyFormatter.compactCell(499, language: .indonesian) == "<1")
        #expect(MoneyFormatter.compactCell(500, language: .indonesian) == "1")
        #expect(MoneyFormatter.compactCell(45_000, language: .english) == "45")
        #expect(MoneyFormatter.compactCell(999_499, language: .indonesian) == "999")
    }

    @Test func compactCellSwitchesToMillions() {
        #expect(MoneyFormatter.compactCell(999_500, language: .indonesian) == "1jt")
        #expect(MoneyFormatter.compactCell(9_500_000, language: .indonesian) == "9,5jt")
        #expect(MoneyFormatter.compactCell(9_500_000, language: .english) == "9.5M")
        #expect(MoneyFormatter.compactCell(100_400_000, language: .indonesian) == "100jt")
    }

    @Test func compactCellHandlesBillions() {
        #expect(MoneyFormatter.compactCell(1_250_000_000, language: .indonesian) == "1.250jt")
    }

    @Test func compactTotalKeepsTwoDecimals() {
        #expect(MoneyFormatter.compactTotal(2_234_200, language: .indonesian) == "2,23 jt")
        #expect(MoneyFormatter.compactTotal(3_000_000, language: .english) == "3M")
        #expect(MoneyFormatter.compactTotal(812_400, language: .indonesian) == "812.400")
    }

    @Test func plainStylesDropRupiah() {
        #expect(MoneyFormatter.plain(31_000, language: .indonesian) == "31.000")
        #expect(MoneyFormatter.plainSigned(-5_000, language: .english) == "\u{2212}5,000")
        #expect(MoneyFormatter.plainNet(9_015_800, language: .indonesian) == "+9.015.800")
        #expect(MoneyFormatter.plainNet(0, language: .english) == "0")
    }

    @Test func compactCellShowsZeroAndDropsDecimalsFromHundredMillion() {
        #expect(MoneyFormatter.compactCell(0, language: .indonesian) == "0")
        #expect(MoneyFormatter.compactCell(99_400_000, language: .indonesian) == "99,4jt")
        #expect(MoneyFormatter.compactCell(100_000_000, language: .english) == "100M")
    }

    @Test func roundsHalvesAwayFromZero() {
        #expect(MoneyFormatter.compactCell(2_500, language: .english) == "3")
        #expect(MoneyFormatter.plainWhole(Decimal(string: "101554.5") ?? 0, language: .indonesian) == "101.555")
        #expect(MoneyFormatter.plainWhole(Decimal(string: "101556.5") ?? 0, language: .indonesian) == "101.557")
    }

    @Test func spokenAverageRoundsLikeTheShownOne() {
        for average in ["101554.5", "101556.5", "101555.49"].compactMap({ Decimal(string: $0) }) {
            let shown = MoneyFormatter.plainWhole(average, language: .indonesian)
            #expect(MoneyFormatter.wholeString(average, language: .indonesian) == "Rp" + shown)
        }
        #expect(MoneyFormatter.wholeString(Decimal(string: "101554.5") ?? 0, language: .indonesian) == "Rp101.555")
        #expect(MoneyFormatter.wholeString(Decimal(string: "101556.5") ?? 0, language: .indonesian) == "Rp101.557")
    }

    @Test func compactCellBoundariesInBothLanguages() {
        let boundaries: [(amount: Decimal, english: String, indonesian: String)] = [
            (499, "<1", "<1"),
            (500, "1", "1"),
            (999_499, "999", "999"),
            (999_500, "1M", "1jt"),
            (9_500_000, "9.5M", "9,5jt"),
            (99_950_000, "100M", "100jt"),
            (100_000_000, "100M", "100jt"),
        ]
        for boundary in boundaries {
            #expect(MoneyFormatter.compactCell(boundary.amount, language: .english) == boundary.english)
            #expect(MoneyFormatter.compactCell(boundary.amount, language: .indonesian) == boundary.indonesian)
        }
    }
}

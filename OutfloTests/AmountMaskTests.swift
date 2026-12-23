//
//  AmountMaskTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 23/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

/// Pins what replaces an amount while the owner hides amounts.
@MainActor
@Suite struct AmountMaskTests {
    @Test(arguments: [0, 5, -5_000, 123_456_789] as [Decimal])
    func hiddenAmountsLookTheSame(amount: Decimal) {
        let mask = AmountMask(isHidden: true, language: .english)

        #expect(mask.shown(MoneyFormatter.plainSigned(amount, language: .english)) == "••••••")
        #expect(mask.cell(MoneyFormatter.compactCell(amount, language: .english)) == "•••")
        #expect(mask.spoken(MoneyFormatter.signedString(amount, language: .english)) == "Amount hidden")
    }

    @Test func hiddenAmountIsSpokenInIndonesian() {
        #expect(AmountMask(isHidden: true, language: .indonesian).spoken("Rp5.000") == "Nominal disembunyikan")
    }

    @Test func visibleAmountsAreUnchanged() {
        let mask = AmountMask(isHidden: false, language: .english)

        #expect(mask.shown("\u{2212}5,000") == "\u{2212}5,000")
        #expect(mask.cell("45") == "45")
        #expect(mask.spoken("\u{2212}Rp5,000") == "\u{2212}Rp5,000")
    }

    @Test(arguments: AppLanguage.allCases, ["summary.average %@", "summary.peak %@"])
    func dotsKeepTheirEmphasis(language: AppLanguage, key: String) {
        let text = DailyFigures.emphasized(key, amount: "••••••", language: language)

        #expect(!String(text.characters).contains("*"))
        #expect(text.runs.contains { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true })
    }
}

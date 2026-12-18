//
//  ComponentTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Testing
@testable import Outflo

@MainActor
@Suite struct ComponentTests {
    private func bcaCategory(_ name: String) -> Domain.Category {
        Domain.Category(name: name, origin: .bca, colorKey: .green, symbolName: "cart.fill")
    }

    @Test func rupiahEnglish() {
        #expect(MoneyFormatter.string(31_000, language: .english) == "Rp31,000")
    }

    @Test func rupiahIndonesian() {
        #expect(MoneyFormatter.string(31_000, language: .indonesian) == "Rp31.000")
        #expect(MoneyFormatter.string(Decimal(string: "1250000.5") ?? 0, language: .indonesian) == "Rp1.250.000,5")
    }

    @Test func wholeRupiahDropsFraction() {
        let average = Decimal(string: "122177.78") ?? 0
        #expect(MoneyFormatter.wholeString(average, language: .english) == "Rp122,178")
        #expect(MoneyFormatter.wholeString(average, language: .indonesian) == "Rp122.178")
    }

    @Test func knownCategoryTranslates() {
        #expect(CategoryDisplayName.name(for: bcaCategory("Groceries"), language: .indonesian) == "Belanja Harian")
        #expect(CategoryDisplayName.name(for: bcaCategory("Groceries"), language: .english) == "Groceries")
    }

    @Test func unknownCategoryKeepsName() {
        let userCategory = Domain.Category(name: "Hobi", origin: .user, colorKey: .pink, symbolName: "tag.fill")
        #expect(CategoryDisplayName.name(for: userCategory, language: .indonesian) == "Hobi")
        #expect(CategoryDisplayName.name(for: nil, language: .indonesian) == "Tanpa Kategori")
    }

    @Test func localizerUsesChosenLanguage() {
        #expect(Localizer.string("tab.settings", language: .indonesian) == "Pengaturan")
        #expect(Localizer.string("tab.settings", language: .english) == "Settings")
    }
}

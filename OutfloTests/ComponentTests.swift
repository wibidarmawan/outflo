//
//  ComponentTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import SwiftUI
import Testing
@testable import Outflo

@MainActor
@Suite struct ComponentTests {
    private func bcaCategory(_ name: String) -> Domain.Category {
        Domain.Category(name: name, origin: .bca, colorKey: .green, symbolName: "cart.fill")
    }

    private func wallet(from preset: WalletPreset) -> Wallet {
        Wallet(
            name: preset.name,
            type: preset.type,
            presetKey: preset.key,
            colorKey: preset.colorKey,
            symbolName: preset.symbolName,
            openingBalance: 0,
            balanceStartDate: Date(timeIntervalSince1970: 1_800_000_000)
        )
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

    @Test func signedBalancePutsMinusBeforeRupiah() {
        #expect(MoneyFormatter.signedString(-5_000, language: .english) == "\u{2212}Rp5,000")
        #expect(MoneyFormatter.signedString(5_000, language: .indonesian) == "Rp5.000")
        #expect(MoneyFormatter.signedString(0, language: .english) == "Rp0")
    }

    @Test func netShowsPlusOrMinus() {
        #expect(MoneyFormatter.netString(10_992_500, language: .english) == "+Rp10,992,500")
        #expect(MoneyFormatter.netString(-5_000, language: .indonesian) == "\u{2212}Rp5.000")
        #expect(MoneyFormatter.netString(0, language: .english) == "Rp0")
    }

    @Test(arguments: [
        (Decimal(1_000_000), TransactionKind.income, "+Rp1.000.000"),
        (Decimal(75_000), .expense, "\u{2212}Rp75.000"),
        (Decimal(5_000), .adjustment, "+Rp5.000"),
        (Decimal(-5_000), .adjustment, "\u{2212}Rp5.000"),
        (Decimal(200_000), .transfer, "Rp200.000"),
        (Decimal(200_000), nil, "Rp200.000"),
    ] as [(Decimal, TransactionKind?, String)])
    func rowAmountsShowRupiahAndSign(amount: Decimal, kind: TransactionKind?, expected: String) {
        let text = TransactionRow.signedAmount(amount, kind: kind, language: .indonesian)
        #expect(String(text.characters) == expected)
    }

    @Test func onlyTheSignOfARowAmountIsColored() {
        let expense = TransactionRow.signedAmount(75_000, kind: .expense, language: .english)
        #expect(expense.runs.map(\.swiftUI.foregroundColor) == [Color(.expenseText), nil])

        let income = TransactionRow.signedAmount(75_000, kind: .income, language: .english)
        #expect(income.runs.map(\.swiftUI.foregroundColor) == [Color(.incomeText), nil])

        let transfer = TransactionRow.signedAmount(75_000, kind: .transfer, language: .english)
        #expect(transfer.runs.map(\.swiftUI.foregroundColor) == [nil])
    }

    @Test func dateLineNamesTheWalletWhenThereIsOne() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 9, minute: 20)))
        let locale = AppLanguage.indonesian.locale
        let time = TransactionRow.dateAndWallet(date, format: TransactionRow.timeOnly, walletName: nil, locale: locale)
        let timeAndWallet = TransactionRow.dateAndWallet(date, format: TransactionRow.timeOnly, walletName: "GoPay", locale: locale)
        #expect(time == "09.20")
        #expect(timeAndWallet == "09.20\u{00A0}· GoPay")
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

    @Test func amountInputParsesAndFormats() {
        let posix = Locale(identifier: "en_US_POSIX")
        #expect(AmountInput.parse("31,000", language: .english) == 31_000)
        #expect(AmountInput.parse("Rp7,500.50", language: .english) == Decimal(string: "7500.50", locale: posix))
        #expect(AmountInput.parse("1,500", language: .english) == 1_500)
        #expect(AmountInput.parse("1,000,000", language: .english) == 1_000_000)
        #expect(AmountInput.parse("1,5", language: .english) == nil)
        #expect(AmountInput.parse("10,00", language: .english) == nil)

        #expect(AmountInput.parse("31.000", language: .indonesian) == 31_000)
        #expect(AmountInput.parse("7.500,50", language: .indonesian) == Decimal(string: "7500.50", locale: posix))
        #expect(AmountInput.parse("Rp 1.000.000", language: .indonesian) == 1_000_000)
        #expect(AmountInput.parse("1,5", language: .indonesian) == Decimal(string: "1.5", locale: posix))
        #expect(AmountInput.parse("1.5", language: .indonesian) == nil)
        #expect(AmountInput.parse("31a000", language: .indonesian) == nil)

        #expect(AmountInput.text(for: 31_000, language: .indonesian) == "31.000")
        #expect(AmountInput.text(for: 31_000, language: .english) == "31,000")
    }

    @Test func amountIsGroupedWhileTyping() {
        #expect(AmountInput.grouped("1231", previous: "123", language: .english) == "1,231")
        #expect(AmountInput.grouped("123.1231", previous: "123.123", language: .indonesian) == "1.231.231")
        #expect(AmountInput.grouped("1,23", previous: "1,234", language: .english) == "123")
        #expect(AmountInput.grouped("1234", previous: "1,234", language: .english) == "1,234")
        #expect(AmountInput.grouped("7500,5", previous: "", language: .indonesian) == "7.500,5")
        #expect(AmountInput.grouped("7,500.", previous: "7,500", language: .english) == "7,500.")
        #expect(AmountInput.grouped("", previous: "1", language: .english).isEmpty)
    }

    @Test func groupingKeepsAMisplacedSeparator() {
        #expect(AmountInput.grouped("1,", previous: "1", language: .english) == "1,")
        #expect(AmountInput.grouped("1,5", previous: "1,", language: .english) == "1,5")
        #expect(AmountInput.grouped("1.5", previous: "", language: .indonesian) == "1.5")
        #expect(AmountInput.grouped("1,234,", previous: "1,234", language: .english) == "1,234,")
        #expect(AmountInput.grouped("1,234,5", previous: "1,234,", language: .english) == "1,234,5")
        #expect(AmountInput.grouped("31a000", previous: "31000", language: .english) == "31a000")
    }

    @Test func groupingKeepsAPastedMisplacedSeparator() {
        #expect(AmountInput.grouped("12.50", previous: "50.000", language: .indonesian) == "12.50")
        #expect(AmountInput.grouped("3.5", previous: "50.000", language: .indonesian) == "3.5")
        #expect(AmountInput.grouped("12,5", previous: "7,500", language: .english) == "12,5")
        #expect(AmountInput.grouped("1,967", previous: "1,234,567", language: .english) == "1,967")
        #expect(AmountInput.grouped("1111,111", previous: "111,111", language: .english) == "1,111,111")
    }

    @Test func groupingKeepsTheCaretBetweenTheSameDigits() {
        #expect(AmountInput.caretOffset(4, in: "1231", movedTo: "1,231", language: .english) == 5)
        #expect(AmountInput.caretOffset(2, in: "19,234", movedTo: "19,234", language: .english) == 2)
        #expect(AmountInput.caretOffset(2, in: "123123", movedTo: "123,123", language: .english) == 2)
        #expect(AmountInput.caretOffset(1, in: "1234", movedTo: "1,234", language: .english) == 1)
        #expect(AmountInput.caretOffset(0, in: "1234", movedTo: "1,234", language: .english) == 0)
    }

    @Test func walletDisplayNameTranslatesCash() throws {
        let cash = wallet(from: try #require(WalletPresets.preset(key: "cash")))
        #expect(WalletDisplayName.name(for: cash, language: .english) == "Cash")
        #expect(WalletDisplayName.name(for: cash, language: .indonesian) == "Tunai")
        #expect(WalletDisplayName.name(for: nil, language: .english) == "No wallet")
        #expect(WalletDisplayName.name(for: nil, language: .indonesian) == "Tanpa wallet")
        #expect(WalletDisplayName.name(for: wallet(from: WalletPresets.bca), language: .indonesian) == "BCA")
        var renamedCash = cash
        renamedCash.name = "Dompet"
        #expect(WalletDisplayName.name(for: renamedCash, language: .english) == "Dompet")
        #expect(WalletDisplayName.name(for: renamedCash, language: .indonesian) == "Dompet")
        let cashPreset = try #require(WalletPresets.preset(key: "cash"))
        #expect(WalletDisplayName.name(forPreset: cashPreset, language: .indonesian) == "Tunai")
        #expect(WalletDisplayName.name(forPreset: WalletPresets.bca, language: .indonesian) == "BCA")
    }

    @Test func localizerUsesChosenLanguage() {
        #expect(Localizer.string("tab.settings", language: .indonesian) == "Pengaturan")
        #expect(Localizer.string("tab.settings", language: .english) == "Settings")
    }

    @Test func presetCategoriesShowTranslatedNames() {
        let food = Domain.Category(
            name: "Food & Drinks", origin: .preset, colorKey: .orange, symbolName: "fork.knife", kind: .expense, presetKey: "food"
        )
        let kopi = Domain.Category(name: "Kopi", origin: .user, colorKey: .pink, symbolName: "tag.fill")
        let bcaFood = bcaCategory("Food & Beverage")

        #expect(CategoryDisplayName.name(for: food, language: .english) == "Food & Drinks")
        #expect(CategoryDisplayName.name(for: food, language: .indonesian) == "Makan & Minum")
        #expect(CategoryDisplayName.name(for: kopi, language: .indonesian) == "Kopi")
        #expect(CategoryDisplayName.name(for: bcaFood, language: .indonesian) == "Makanan & Minuman")
    }

    @Test func sortedPutsOtherLast() {
        let other = Domain.Category(
            name: "Other", origin: .preset, colorKey: .indigo, symbolName: "square.grid.2x2.fill", kind: .expense, presetKey: CategoryPresets.otherKey
        )
        let transport = Domain.Category(
            name: "Transport", origin: .preset, colorKey: .blue, symbolName: "car.fill", kind: .expense, presetKey: "transport"
        )
        let food = Domain.Category(
            name: "Food & Drinks", origin: .preset, colorKey: .orange, symbolName: "fork.knife", kind: .expense, presetKey: "food"
        )

        let sorted = CategoryDisplayName.sorted([other, transport, food], language: .indonesian)

        #expect(sorted.map { CategoryDisplayName.name(for: $0, language: .indonesian) } == [
            "Makan & Minum",
            "Transportasi",
            "Lainnya",
        ])
    }

    @Test func presetSelectionStartsWithDefaultsAndLocksOther() throws {
        var selection = CategoryPresetSelection()
        let expenseOther = CategoryPresets.other(.expense)
        let shopping = try #require(CategoryPresets.all.first { $0.kind == .expense && $0.key == "shopping" })

        #expect(selection.presets == CategoryPresets.defaultSelection)
        #expect(selection.contains(expenseOther))
        #expect(!selection.contains(shopping))

        selection.toggle(expenseOther)
        #expect(selection.contains(expenseOther))

        selection.toggle(shopping)
        #expect(selection.contains(shopping))

        selection.toggle(shopping)
        #expect(!selection.contains(shopping))
    }
}

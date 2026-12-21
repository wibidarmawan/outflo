//
//  CategoryPresetTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct CategoryPresetTests {
    @Test func presetsMatchSpecList() {
        let expense = CategoryPresets.presets(of: .expense)
        let income = CategoryPresets.presets(of: .income)

        #expect(expense.map(\.key) == [
            "food", "groceries", "transport", "bills", "shopping", "entertainment",
            "health", "education", "work", "home", "fees", "other",
        ])
        #expect(expense.map(\.name) == [
            "Food & Drinks", "Groceries", "Transport", "Bills & Utilities", "Shopping",
            "Entertainment", "Health", "Education", "Work", "Home", "Fees", "Other",
        ])
        #expect(income.map(\.key) == [
            "salary", "bonus", "incomingTransfer", "investment", "refund", "other",
        ])
        #expect(income.map(\.name) == [
            "Salary", "Bonus", "Incoming Transfer", "Investment", "Refund & Cashback", "Other",
        ])

        let defaultExpenseKeys = Set(
            CategoryPresets.defaultSelection.filter { $0.kind == .expense }.map(\.key)
        )
        let defaultIncomeKeys = Set(
            CategoryPresets.defaultSelection.filter { $0.kind == .income }.map(\.key)
        )
        #expect(defaultExpenseKeys == ["food", "groceries", "transport", "bills", "other"])
        #expect(defaultIncomeKeys == ["salary", "incomingTransfer", "other"])
    }

    @Test func presetsAreUniquePerKind() {
        for kind in CategoryKind.allCases {
            let presets = CategoryPresets.presets(of: kind)
            #expect(Set(presets.map(\.key)).count == presets.count)
            #expect(Set(presets.map { $0.name.lowercased() }).count == presets.count)
        }
    }

    @Test func defaultPresetsHaveDistinctColorsPerKind() {
        for kind in CategoryKind.allCases {
            let defaults = CategoryPresets.defaultSelection.filter { $0.kind == kind }
            #expect(Set(defaults.map(\.colorKey)).count == defaults.count)
        }
    }

    @Test func bcaLabelsMapToPresets() {
        let expected: [(String, String)] = [
            ("Food & Beverage", "food"),
            ("Groceries", "groceries"),
            ("Transportation", "transport"),
            ("Utilities", "bills"),
            ("Business Expense", "work"),
            ("Account Transfer", "other"),
            ("Miscellaneous", "other"),
        ]
        let expenseKeys = Set(CategoryPresets.presets(of: .expense).map(\.key))

        for (label, key) in expected {
            let mapped = CategoryPresets.presetKey(forBCALabel: label)
            #expect(mapped == key)
            #expect(expenseKeys.contains(key))
        }
        #expect(CategoryPresets.presetKey(forBCALabel: " groceries ") == "groceries")
        #expect(CategoryPresets.presetKey(forBCALabel: "Health") == nil)
    }

    @Test func bcaIncomeTableMapsAccountTransfer() {
        #expect(CategoryPresets.bcaTransferLabel == "Account Transfer")
        #expect(CategoryPresets.incomePresetKey(forBCACategory: " account transfer ") == "incomingTransfer")
        #expect(CategoryPresets.incomePresetKey(forBCACategory: "Groceries") == nil)
    }

    @Test func mappedPresetsKeepMyBCAStyles() {
        let labels = [
            "Food & Beverage",
            "Groceries",
            "Transportation",
            "Utilities",
            "Business Expense",
        ]
        let expensePresets = CategoryPresets.presets(of: .expense)

        for label in labels {
            let key = CategoryPresets.presetKey(forBCALabel: label)
            let preset = expensePresets.first { $0.key == key }
            let catalogStyle = CategoryCatalog.style(forName: label, existing: [])
            #expect(preset?.colorKey == catalogStyle.colorKey)
            #expect(preset?.symbolName == catalogStyle.symbolName)
        }
    }

    @Test func onlyOwnAndPresetCategoriesCanBeDeleted() {
        let user = Domain.Category(
            name: "Kopi",
            origin: .user,
            colorKey: .pink,
            symbolName: CategoryCatalog.defaultSymbolName
        )
        let food = Domain.Category(
            name: "Food & Drinks",
            origin: .preset,
            colorKey: .orange,
            symbolName: "fork.knife",
            kind: .expense,
            presetKey: "food"
        )
        let bca = Domain.Category(
            name: "Food & Beverage",
            origin: .bca,
            colorKey: .orange,
            symbolName: "fork.knife"
        )
        let expenseOther = Domain.Category(
            name: "Other",
            origin: .preset,
            colorKey: .indigo,
            symbolName: "square.grid.2x2.fill",
            kind: .expense,
            presetKey: CategoryPresets.otherKey
        )
        let incomeOther = Domain.Category(
            name: "Other",
            origin: .preset,
            colorKey: .indigo,
            symbolName: "square.grid.2x2.fill",
            kind: .income,
            presetKey: CategoryPresets.otherKey
        )

        #expect(user.canBeDeleted)
        #expect(food.canBeDeleted)
        #expect(!bca.canBeDeleted)
        #expect(!expenseOther.canBeDeleted)
        #expect(!incomeOther.canBeDeleted)
    }

    @Test func ruleMatchesLabelIgnoringCaseAndEdgeSpaces() {
        let categoryID = UUID()
        let rule = CategoryRule(label: "Groceries", kind: .expense, categoryID: categoryID)

        #expect(rule.matches(label: "  groceries ", kind: .expense))
        #expect(!rule.matches(label: "Groceries", kind: .income))
        #expect(!rule.matches(label: "Grocery", kind: .expense))

        let trimmed = CategoryRule(label: " Kopi ", kind: .expense, categoryID: categoryID)
        #expect(trimmed.label == "Kopi")
    }
}

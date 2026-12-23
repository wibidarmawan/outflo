//
//  CategoryPresets.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// A built-in category preset with its stable key, English name, color and SF Symbol.
public struct CategoryPreset: Hashable, Sendable {
    /// Stable identifier stored on `Category.presetKey` and used for localized display.
    public let key: String
    /// Whether this preset groups expenses or income.
    public let kind: CategoryKind
    /// The English name stored on the category when created.
    public let name: String
    /// Palette color key from `DESIGN.md`.
    public let colorKey: CategoryColorKey
    /// SF Symbol name shown inside the category chip.
    public let symbolName: String
    /// Whether this preset starts selected in onboarding and What's New.
    public let isSelectedByDefault: Bool

    /// Creates a category preset.
    public init(
        key: String,
        kind: CategoryKind,
        name: String,
        colorKey: CategoryColorKey,
        symbolName: String,
        isSelectedByDefault: Bool
    ) {
        self.key = key
        self.kind = kind
        self.name = name
        self.colorKey = colorKey
        self.symbolName = symbolName
        self.isSelectedByDefault = isSelectedByDefault
    }
}

/// Built-in category presets and the myBCA label mapping table.
public enum CategoryPresets {
    /// The preset key reserved for each kind's catch-all Other category.
    public static let otherKey = "other"
    /// The myBCA label used for account transfers.
    public static let bcaTransferLabel = "Account Transfer"

    private static let expenseOther = CategoryPreset(
        key: otherKey,
        kind: .expense,
        name: "Other",
        colorKey: .indigo,
        symbolName: "square.grid.2x2.fill",
        isSelectedByDefault: true
    )

    private static let incomeOther = CategoryPreset(
        key: otherKey,
        kind: .income,
        name: "Other",
        colorKey: .indigo,
        symbolName: "square.grid.2x2.fill",
        isSelectedByDefault: true
    )

    /// Every built-in preset, expenses in display order followed by income.
    public static let all: [CategoryPreset] = [
        // Expense presets
        CategoryPreset(key: "food", kind: .expense, name: "Food & Drinks", colorKey: .orange, symbolName: "fork.knife", isSelectedByDefault: true),
        CategoryPreset(key: "groceries", kind: .expense, name: "Groceries", colorKey: .green, symbolName: "cart.fill", isSelectedByDefault: true),
        CategoryPreset(key: "transport", kind: .expense, name: "Transport", colorKey: .blue, symbolName: "car.fill", isSelectedByDefault: true),
        CategoryPreset(key: "bills", kind: .expense, name: "Bills & Utilities", colorKey: .yellow, symbolName: "bolt.fill", isSelectedByDefault: true),
        CategoryPreset(key: "shopping", kind: .expense, name: "Shopping", colorKey: .pink, symbolName: "bag.fill", isSelectedByDefault: false),
        CategoryPreset(key: "entertainment", kind: .expense, name: "Entertainment", colorKey: .purple, symbolName: "film.fill", isSelectedByDefault: false),
        CategoryPreset(key: "health", kind: .expense, name: "Health", colorKey: .teal, symbolName: "cross.case.fill", isSelectedByDefault: false),
        CategoryPreset(key: "education", kind: .expense, name: "Education", colorKey: .magenta, symbolName: "book.fill", isSelectedByDefault: false),
        CategoryPreset(key: "work", kind: .expense, name: "Work", colorKey: .tan, symbolName: "briefcase.fill", isSelectedByDefault: false),
        CategoryPreset(key: "home", kind: .expense, name: "Home", colorKey: .olive, symbolName: "house.fill", isSelectedByDefault: false),
        CategoryPreset(key: "fees", kind: .expense, name: "Fees", colorKey: .brown, symbolName: "percent", isSelectedByDefault: false),
        expenseOther,
        // Income presets
        CategoryPreset(key: "salary", kind: .income, name: "Salary", colorKey: .green, symbolName: "banknote.fill", isSelectedByDefault: true),
        CategoryPreset(key: "bonus", kind: .income, name: "Bonus", colorKey: .yellow, symbolName: "gift.fill", isSelectedByDefault: false),
        CategoryPreset(key: "incomingTransfer", kind: .income, name: "Incoming Transfer", colorKey: .blue, symbolName: "arrow.down.circle.fill", isSelectedByDefault: true),
        CategoryPreset(key: "investment", kind: .income, name: "Investment", colorKey: .purple, symbolName: "chart.line.uptrend.xyaxis", isSelectedByDefault: false),
        CategoryPreset(key: "refund", kind: .income, name: "Refund & Cashback", colorKey: .orange, symbolName: "arrow.uturn.backward.circle.fill", isSelectedByDefault: false),
        incomeOther,
    ]

    /// The preset with `key` and `kind`; nil when `key` is nil or unknown.
    public static func preset(key: String?, kind: CategoryKind) -> CategoryPreset? {
        all.first { $0.key == key && $0.kind == kind }
    }

    /// Presets of the given kind, in display order.
    public static func presets(of kind: CategoryKind) -> [CategoryPreset] {
        all.filter { $0.kind == kind }
    }

    /// Presets selected by default when setting up categories.
    public static var defaultSelection: [CategoryPreset] {
        all.filter(\.isSelectedByDefault)
    }

    /// The required Other preset for the given kind.
    public static func other(_ kind: CategoryKind) -> CategoryPreset {
        switch kind {
        case .expense: expenseOther
        case .income: incomeOther
        }
    }

    private static let bcaLabelTable: [String: String] = [
        "food & beverage": "food",
        "groceries": "groceries",
        "transportation": "transport",
        "utilities": "bills",
        "business expense": "work",
        "account transfer": otherKey,
        "miscellaneous": otherKey,
    ]

    /// Maps a myBCA notification category label to its expense preset key, ignoring edge spaces and case.
    public static func presetKey(forBCALabel label: String) -> String? {
        let normalized = label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return bcaLabelTable[normalized]
    }

    private static let bcaIncomeCategoryTable: [String: String] = [
        "account transfer": "incomingTransfer",
    ]

    /// Maps a myBCA income notification category to its income preset key, ignoring edge spaces and case.
    public static func incomePresetKey(forBCACategory category: String) -> String? {
        let normalized = category.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return bcaIncomeCategoryTable[normalized]
    }
}

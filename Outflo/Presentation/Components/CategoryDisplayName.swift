//
//  CategoryDisplayName.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation

/// The name shown for a category: presets translate by key, legacy myBCA names by name, others as stored.
enum CategoryDisplayName {
    private static let presetPrefix = "category.preset."
    private static let knownBCAKeys: [String: String] = [
        "Food & Beverage": "category.bca.foodAndBeverage",
        "Transportation": "category.bca.transportation",
        "Groceries": "category.bca.groceries",
        "Utilities": "category.bca.utilities",
        "Business Expense": "category.bca.businessExpense",
    ]
    private static let uncategorizedKey = "category.uncategorized"

    /// Returns the display name of `category` in `language`; nil means uncategorized.
    static func name(for category: Domain.Category?, language: AppLanguage) -> String {
        guard let category else {
            return Localizer.string(uncategorizedKey, language: language)
        }
        if let presetKey = category.presetKey {
            return Localizer.string("\(presetPrefix)\(presetKey)", language: language)
        }
        if let key = knownBCAKeys[category.name] {
            return Localizer.string(key, language: language)
        }
        return category.name
    }

    /// Returns the localized display name of `preset` in `language`.
    static func name(forPreset preset: CategoryPreset, language: AppLanguage) -> String {
        Localizer.string("\(presetPrefix)\(preset.key)", language: language)
    }

    /// Sorts `categories` by localized display name, placing Other last.
    static func sorted(_ categories: [Domain.Category], language: AppLanguage) -> [Domain.Category] {
        categories.sorted { lhs, rhs in
            if lhs.isOther != rhs.isOther {
                return !lhs.isOther
            }
            return name(for: lhs, language: language)
                .localizedStandardCompare(name(for: rhs, language: language)) == .orderedAscending
        }
    }
}

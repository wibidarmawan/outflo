//
//  CategoryDisplayName.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain

/// The name shown for a category: known myBCA names are translated, others are shown as stored.
enum CategoryDisplayName {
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
        guard let key = knownBCAKeys[category.name] else {
            return category.name
        }
        return Localizer.string(key, language: language)
    }
}

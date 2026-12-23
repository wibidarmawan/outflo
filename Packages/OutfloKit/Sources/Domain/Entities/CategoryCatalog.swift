//
//  CategoryCatalog.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Assigns a color and SF Symbol to a category name (spec 7.12).
public enum CategoryCatalog {
    /// A category's color and symbol.
    public typealias Style = (colorKey: CategoryColorKey, symbolName: String)

    /// The symbol for any category outside the known myBCA set.
    public static let defaultSymbolName = "tag.fill"

    /// Colors given to new categories, in order; no expense preset uses them.
    /// Each one is as far as possible from the ones before it; the one nearest to the red for deleting comes last.
    public static let rotation: [CategoryColorKey] = [
        .orchid, .plum, .fuchsia, .mint, .rosewood, .blush, .emerald, .stone, .tangerine,
        .pine, .violet, .cyan, .lilac, .sky, .mustard, .periwinkle, .mauve, .wine,
    ]

    private static let knownStyles: [String: Style] = [
        "Business Expense": (.tan, "briefcase.fill"),
        "Groceries": (.green, "cart.fill"),
        "Food & Beverage": (.orange, "fork.knife"),
        "Transportation": (.blue, "car.fill"),
        "Utilities": (.yellow, "bolt.fill"),
    ]

    /// The color of a category myBCA created, or nil for any other.
    /// The symbol tells it from an owner's category of the same name, since the migration makes both the owner's.
    static func knownColorKey(name: String, symbolName: String) -> CategoryColorKey? {
        guard let known = knownStyles[name], known.symbolName == symbolName else {
            return nil
        }
        return known.colorKey
    }

    /// Returns the style for a new category named `name`.
    /// - Parameter existing: the categories that already exist, used to pick the next rotation color.
    public static func style(forName name: String, existing: [Category]) -> Style {
        if let known = knownStyles[name] {
            return known
        }
        let usedRotationColors = existing.map(\.colorKey).filter(rotation.contains)
        if let unused = rotation.first(where: { !usedRotationColors.contains($0) }) {
            return (unused, defaultSymbolName)
        }
        return (rotation[usedRotationColors.count % rotation.count], defaultSymbolName)
    }
}

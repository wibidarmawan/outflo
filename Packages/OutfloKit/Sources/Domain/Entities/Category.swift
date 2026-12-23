//
//  Category.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// A spending category with its fixed color and SF Symbol.
public struct Category: Equatable, Identifiable, Sendable {
    public let id: UUID
    /// The unique display name, e.g. "Food & Beverage".
    public let name: String
    public let origin: CategoryOrigin
    /// The color assigned when the category was created; it never changes. Screens show `displayColorKey`.
    public let colorKey: CategoryColorKey
    public let symbolName: String
    /// Whether the category is for expenses or for income.
    public let kind: CategoryKind
    /// The key of the preset this category was created from; nil for the owner's own.
    public let presetKey: String?

    /// Creates a category.
    public init(
        id: UUID = UUID(),
        name: String,
        origin: CategoryOrigin,
        colorKey: CategoryColorKey,
        symbolName: String,
        kind: CategoryKind = .expense,
        presetKey: String? = nil
    ) {
        self.id = id
        self.name = name
        self.origin = origin
        self.colorKey = colorKey
        self.symbolName = symbolName
        self.kind = kind
        self.presetKey = presetKey
    }
}

// MARK: - Naming

public extension Category {
    /// Whether the category is named `name`, ignoring case: names are unique that way.
    func isNamed(_ name: String) -> Bool {
        self.name.caseInsensitiveCompare(name) == .orderedSame
    }

    /// Whether this category is its kind's required Other preset.
    var isOther: Bool {
        presetKey == CategoryPresets.otherKey
    }

    /// Whether the owner can delete this category: myBCA categories and Other cannot be deleted.
    var canBeDeleted: Bool {
        origin != .bca && !isOther
    }

    /// The color to show: a preset's own color, also for an old myBCA category; otherwise the stored one.
    var displayColorKey: CategoryColorKey {
        CategoryPresets.preset(key: presetKey, kind: kind)?.colorKey
            ?? CategoryCatalog.knownColorKey(name: name, symbolName: symbolName)
            ?? colorKey
    }

    /// Whether this category represents the given preset.
    func matches(_ preset: CategoryPreset) -> Bool {
        kind == preset.kind && presetKey == preset.key
    }
}

/// Whether a category came from myBCA, from the built-in presets or from the owner.
public enum CategoryOrigin: String, Sendable {
    case bca, user, preset
}

/// Whether a category groups expenses or income.
public enum CategoryKind: String, CaseIterable, Sendable {
    case expense, income
}

/// The palette color a category is drawn with; the raw value is stored, so cases are never renamed.
public enum CategoryColorKey: String, CaseIterable, Sendable {
    /// Used by presets and wallets.
    case purple, green, orange, blue, yellow, pink, teal, indigo
    /// Used by presets only.
    case magenta, tan, olive, brown
    /// Given to new categories, in `CategoryCatalog.rotation` order.
    case orchid, plum, fuchsia, mint, rosewood, blush, emerald, stone, tangerine
    case pine, violet, cyan, lilac, sky, mustard, periwinkle, mauve, wine
}

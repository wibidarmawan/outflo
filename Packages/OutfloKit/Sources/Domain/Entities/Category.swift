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
    /// The color assigned when the category was created; it never changes.
    public let colorKey: CategoryColorKey
    public let symbolName: String

    /// Creates a category.
    public init(id: UUID = UUID(), name: String, origin: CategoryOrigin, colorKey: CategoryColorKey, symbolName: String) {
        self.id = id
        self.name = name
        self.origin = origin
        self.colorKey = colorKey
        self.symbolName = symbolName
    }
}

// MARK: - Naming

public extension Category {
    /// Whether the category is named `name`, ignoring case: names are unique that way.
    func isNamed(_ name: String) -> Bool {
        self.name.caseInsensitiveCompare(name) == .orderedSame
    }
}

/// Whether a category came from myBCA or from the owner.
public enum CategoryOrigin: String, Sendable {
    case bca, user
}

/// The palette color a category is drawn with; the raw value is stored, so cases are never renamed.
public enum CategoryColorKey: String, CaseIterable, Sendable {
    case purple, green, orange, blue, yellow, pink, teal, indigo
}

//
//  CategoryModel.swift
//  Data
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import SwiftData

/// SwiftData record of a `Category`; enums are stored as raw strings.
@Model
final class CategoryModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var origin: String
    var colorKey: String
    var symbolName: String
    // Columns added with income and wallets: each has a default so an existing store migrates lightweight.
    var kind: String = "expense"
    var presetKey: String?

    /// Creates a record from a Domain category.
    init(_ entity: Domain.Category) {
        id = entity.id
        name = entity.name
        origin = entity.origin.rawValue
        colorKey = entity.colorKey.rawValue
        symbolName = entity.symbolName
        kind = entity.kind.rawValue
        presetKey = entity.presetKey
    }

    /// Copies `entity` into this record.
    func update(from entity: Domain.Category) {
        name = entity.name
        origin = entity.origin.rawValue
        colorKey = entity.colorKey.rawValue
        symbolName = entity.symbolName
        kind = entity.kind.rawValue
        presetKey = entity.presetKey
    }

    /// The Domain category. An unknown color falls back to the first rotation color and an unknown kind to expense.
    var entity: Domain.Category {
        Domain.Category(
            id: id,
            name: name,
            origin: CategoryOrigin(rawValue: origin) ?? .user,
            colorKey: CategoryColorKey(rawValue: colorKey) ?? CategoryCatalog.rotation[0],
            symbolName: symbolName,
            kind: CategoryKind(rawValue: kind) ?? .expense,
            presetKey: presetKey
        )
    }
}

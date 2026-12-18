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

    /// Creates a record from a Domain category.
    init(_ entity: Domain.Category) {
        id = entity.id
        name = entity.name
        origin = entity.origin.rawValue
        colorKey = entity.colorKey.rawValue
        symbolName = entity.symbolName
    }

    /// Copies `entity` into this record.
    func update(from entity: Domain.Category) {
        name = entity.name
        origin = entity.origin.rawValue
        colorKey = entity.colorKey.rawValue
        symbolName = entity.symbolName
    }

    /// The Domain category. An unknown color falls back to the first rotation color.
    var entity: Domain.Category {
        Domain.Category(
            id: id,
            name: name,
            origin: CategoryOrigin(rawValue: origin) ?? .user,
            colorKey: CategoryColorKey(rawValue: colorKey) ?? CategoryCatalog.rotation[0],
            symbolName: symbolName
        )
    }
}

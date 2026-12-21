//
//  CategoryRuleModel.swift
//  Data
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import Foundation
import SwiftData

/// SwiftData record of a learned `CategoryRule`; kind is stored as its raw string.
@Model
final class CategoryRuleModel {
    @Attribute(.unique) var id: UUID
    var label: String
    var kind: String = "expense"
    var categoryID: UUID

    /// Creates a record from a Domain category rule.
    init(_ entity: CategoryRule) {
        id = entity.id
        label = entity.label
        kind = entity.kind.rawValue
        categoryID = entity.categoryID
    }

    /// Copies `entity` into this record.
    func update(from entity: CategoryRule) {
        label = entity.label
        kind = entity.kind.rawValue
        categoryID = entity.categoryID
    }

    /// The Domain category rule. An unknown kind falls back to expense.
    var entity: CategoryRule {
        CategoryRule(
            id: id,
            label: label,
            kind: CategoryKind(rawValue: kind) ?? .expense,
            categoryID: categoryID
        )
    }
}

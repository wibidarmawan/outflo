//
//  MoneyOwedModel.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import SwiftData

/// SwiftData record of a `MoneyOwed`.
@Model
final class MoneyOwedModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var remainingAmount: Decimal
    var dueDate: Date?
    var createdAt: Date

    /// Creates a record from a Domain item.
    init(_ entity: MoneyOwed) {
        id = entity.id
        name = entity.name
        remainingAmount = entity.remainingAmount
        dueDate = entity.dueDate
        createdAt = entity.createdAt
    }

    /// Copies `entity` into this record.
    func update(from entity: MoneyOwed) {
        name = entity.name
        remainingAmount = entity.remainingAmount
        dueDate = entity.dueDate
        createdAt = entity.createdAt
    }

    /// The Domain item.
    var entity: MoneyOwed {
        MoneyOwed(id: id, name: name, remainingAmount: remainingAmount, dueDate: dueDate, createdAt: createdAt)
    }
}

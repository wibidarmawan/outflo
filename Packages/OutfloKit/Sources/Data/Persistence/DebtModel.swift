//
//  DebtModel.swift
//  Data
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation
import SwiftData

/// SwiftData record of a `Debt`.
@Model
final class DebtModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var remainingAmount: Decimal
    var dueDate: Date
    var dueDay: Int
    var repeatsMonthly: Bool
    var monthlyInstallment: Decimal?
    var createdAt: Date

    /// Creates a record from a Domain debt.
    init(_ entity: Debt) {
        id = entity.id
        name = entity.name
        remainingAmount = entity.remainingAmount
        dueDate = entity.dueDate
        dueDay = entity.dueDay
        repeatsMonthly = entity.repeatsMonthly
        monthlyInstallment = entity.monthlyInstallment
        createdAt = entity.createdAt
    }

    /// Copies `entity` into this record.
    func update(from entity: Debt) {
        name = entity.name
        remainingAmount = entity.remainingAmount
        dueDate = entity.dueDate
        dueDay = entity.dueDay
        repeatsMonthly = entity.repeatsMonthly
        monthlyInstallment = entity.monthlyInstallment
        createdAt = entity.createdAt
    }

    /// The Domain debt.
    var entity: Debt {
        Debt(
            id: id,
            name: name,
            remainingAmount: remainingAmount,
            dueDate: dueDate,
            dueDay: dueDay,
            repeatsMonthly: repeatsMonthly,
            monthlyInstallment: monthlyInstallment,
            createdAt: createdAt
        )
    }
}

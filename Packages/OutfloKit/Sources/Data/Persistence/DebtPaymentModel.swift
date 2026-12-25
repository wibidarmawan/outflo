//
//  DebtPaymentModel.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import SwiftData

/// SwiftData record of a `DebtPayment`. It keeps a plain `debtID` instead of a relationship, so `DebtModel` stays as it is.
@Model
final class DebtPaymentModel {
    @Attribute(.unique) var id: UUID
    var debtID: UUID
    var amount: Decimal
    var paidAt: Date
    var dueDate: Date
    var nextDueDate: Date
    var recordedAt: Date

    /// Creates a record from a Domain payment.
    init(_ entity: DebtPayment) {
        id = entity.id
        debtID = entity.debtID
        amount = entity.amount
        paidAt = entity.paidAt
        dueDate = entity.dueDate
        nextDueDate = entity.nextDueDate
        recordedAt = entity.recordedAt
    }

    /// The Domain payment.
    var entity: DebtPayment {
        DebtPayment(
            id: id,
            debtID: debtID,
            amount: amount,
            paidAt: paidAt,
            dueDate: dueDate,
            nextDueDate: nextDueDate,
            recordedAt: recordedAt
        )
    }
}

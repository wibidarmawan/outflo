//
//  TransactionModel.swift
//  Data
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import SwiftData

/// SwiftData record of a `Transaction`; enums are stored as raw strings.
@Model
final class TransactionModel {
    @Attribute(.unique) var id: UUID
    var amount: Decimal?
    var date: Date
    var categoryID: UUID?
    /// Stored as "place" before notes replaced places; `originalName` migrates those values.
    @Attribute(originalName: "place") var note: String?
    var status: String
    var source: String
    var parseResult: String
    var rawText: String?
    var possibleDuplicate: Bool
    var createdAt: Date

    /// Creates a record from a Domain transaction.
    init(_ entity: Transaction) {
        id = entity.id
        amount = entity.amount
        date = entity.date
        categoryID = entity.categoryID
        note = entity.note
        status = entity.status.rawValue
        source = entity.source.rawValue
        parseResult = entity.parseResult.rawValue
        rawText = entity.rawText
        possibleDuplicate = entity.possibleDuplicate
        createdAt = entity.createdAt
    }

    /// Copies the editable fields of `entity` into this record.
    func update(from entity: Transaction) {
        amount = entity.amount
        date = entity.date
        categoryID = entity.categoryID
        note = entity.note
        status = entity.status.rawValue
        parseResult = entity.parseResult.rawValue
        possibleDuplicate = entity.possibleDuplicate
    }

    /// The Domain transaction. Unknown raw values fall back to the states that keep a row visible for review.
    var entity: Transaction {
        Transaction(
            id: id,
            amount: amount,
            date: date,
            categoryID: categoryID,
            note: note,
            status: TransactionStatus(rawValue: status) ?? .pending,
            source: TransactionSource(rawValue: source) ?? .notification,
            parseResult: ParseResult(rawValue: parseResult) ?? .unrecognized,
            rawText: rawText,
            possibleDuplicate: possibleDuplicate,
            createdAt: createdAt
        )
    }
}

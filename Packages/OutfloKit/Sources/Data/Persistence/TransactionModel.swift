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
    // Columns added with income and wallets: each has a default so an existing store migrates lightweight.
    /// Stored as "unknown" when the kind is nil; the default is what a migrated legacy row reads.
    var kind: String = "expense"
    var walletID: UUID?
    var destinationWalletID: UUID?
    var label: String?
    var categoryGuessed: Bool = false
    var possiblePromo: Bool = false
    var counterpartRawText: String?
    var pairedRawText: String?
    var pairedDate: Date?
    var moneyOwedID: UUID?

    /// The stored value of a transaction whose kind is nil.
    private static let unknownKind = "unknown"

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
        kind = entity.kind?.rawValue ?? Self.unknownKind
        walletID = entity.walletID
        destinationWalletID = entity.destinationWalletID
        label = entity.label
        categoryGuessed = entity.categoryGuessed
        possiblePromo = entity.possiblePromo
        counterpartRawText = entity.counterpartRawText
        pairedRawText = entity.pairedRawText
        pairedDate = entity.pairedDate
        moneyOwedID = entity.moneyOwedID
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
        kind = entity.kind?.rawValue ?? Self.unknownKind
        walletID = entity.walletID
        destinationWalletID = entity.destinationWalletID
        label = entity.label
        categoryGuessed = entity.categoryGuessed
        possiblePromo = entity.possiblePromo
        counterpartRawText = entity.counterpartRawText
        pairedRawText = entity.pairedRawText
        pairedDate = entity.pairedDate
        moneyOwedID = entity.moneyOwedID
    }

    /// The Domain transaction. Unknown raw values fall back to the states that keep a row visible for review;
    /// an unknown kind reads back as nil.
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
            createdAt: createdAt,
            kind: TransactionKind(rawValue: kind),
            walletID: walletID,
            destinationWalletID: destinationWalletID,
            label: label,
            categoryGuessed: categoryGuessed,
            possiblePromo: possiblePromo,
            counterpartRawText: counterpartRawText,
            pairedRawText: pairedRawText,
            pairedDate: pairedDate,
            moneyOwedID: moneyOwedID
        )
    }
}

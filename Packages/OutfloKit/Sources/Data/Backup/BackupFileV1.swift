//
//  BackupFileV1.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation

/// The backup file, versions 1 and 2. Its property names are the file's keys, so they never change.
struct BackupFileV1: Codable {
    /// Marks a file as Outflo's.
    static let appName = "Outflo"
    /// The `formatVersion` written now; 2 added a transaction's `moneyOwedID`.
    static let version = 2
    /// The oldest `formatVersion` this layout still reads.
    static let oldestVersion = 1

    // MARK: - Properties

    private let app: String
    private let formatVersion: Int
    private let exportedAt: Date
    private let appVersion: String
    private let transactions: [TransactionRecord]
    private let categories: [CategoryRecord]
    private let categoryRules: [CategoryRuleRecord]
    private let wallets: [WalletRecord]
    private let debts: [DebtRecord]
    private let debtPayments: [DebtPaymentRecord]
    private let moneyOwed: [MoneyOwedRecord]
    private let fixedAssets: [FixedAssetRecord]
    private let dismissedTransferPairs: [TransferPairRecord]

    // MARK: - Conversion

    /// The file that holds `backup`.
    init(_ backup: Backup) {
        app = Self.appName
        formatVersion = Self.version
        exportedAt = backup.exportedAt
        appVersion = backup.appVersion
        transactions = backup.records.transactions.map(TransactionRecord.init)
        categories = backup.records.categories.map(CategoryRecord.init)
        categoryRules = backup.records.categoryRules.map(CategoryRuleRecord.init)
        wallets = backup.records.wallets.map(WalletRecord.init)
        debts = backup.records.debts.map(DebtRecord.init)
        debtPayments = backup.records.debtPayments.map(DebtPaymentRecord.init)
        moneyOwed = backup.records.moneyOwed.map(MoneyOwedRecord.init)
        fixedAssets = backup.records.fixedAssets.map(FixedAssetRecord.init)
        dismissedTransferPairs = backup.dismissedTransferPairs.map(TransferPairRecord.init)
    }

    /// The backup this file holds.
    /// - Throws: `BackupError.unreadable` for a value this version never writes, or an id used twice.
    func backup() throws -> Backup {
        try Backup(
            records: OutfloRecords(
                transactions: Self.uniqueByID(transactions.map { try $0.entity() }),
                categories: Self.uniqueByID(categories.map { try $0.entity() }),
                categoryRules: Self.uniqueByID(categoryRules.map { try $0.entity() }),
                wallets: Self.uniqueByID(wallets.map { try $0.entity() }),
                debts: Self.uniqueByID(debts.map { try $0.entity() }),
                debtPayments: Self.uniqueByID(debtPayments.map { try $0.entity() }),
                moneyOwed: Self.uniqueByID(moneyOwed.map { try $0.entity() }),
                fixedAssets: Self.uniqueByID(fixedAssets.map { try $0.entity() })
            ),
            dismissedTransferPairs: Set(dismissedTransferPairs.map(\.pair)),
            exportedAt: exportedAt,
            appVersion: appVersion
        )
    }

    // MARK: - Values

    /// The amount `text` spells out in full: `Decimal(string:)` alone reads "12abc" as 12.
    private static func amount(_ text: String) throws -> Decimal {
        guard let amount = Decimal(string: text), amount.description == text else {
            throw BackupError.unreadable
        }
        return amount
    }

    /// The enum case `rawValue` names; `BackupError.unreadable` when there is none.
    private static func value<Value: RawRepresentable<String>>(_ rawValue: String) throws -> Value {
        guard let value = Value(rawValue: rawValue) else { throw BackupError.unreadable }
        return value
    }

    /// `records` unchanged; `BackupError.unreadable` when two share an id.
    private static func uniqueByID<Record: Identifiable>(_ records: [Record]) throws -> [Record] {
        guard Set(records.map(\.id)).count == records.count else { throw BackupError.unreadable }
        return records
    }
}

// MARK: - Records

private extension BackupFileV1 {
    /// A `Transaction` in the file.
    struct TransactionRecord: Codable {
        let id: UUID
        let amount: String?
        let date: Date
        let categoryID: UUID?
        let note: String?
        let status: String
        let source: String
        let parseResult: String
        let rawText: String?
        let possibleDuplicate: Bool
        let createdAt: Date
        let kind: String?
        let walletID: UUID?
        let destinationWalletID: UUID?
        let label: String?
        let categoryGuessed: Bool
        let possiblePromo: Bool
        let counterpartRawText: String?
        let pairedRawText: String?
        let pairedDate: Date?
        let moneyOwedID: UUID?

        init(_ entity: Transaction) {
            id = entity.id
            amount = entity.amount?.description
            date = entity.date
            categoryID = entity.categoryID
            note = entity.note
            status = entity.status.rawValue
            source = entity.source.rawValue
            parseResult = entity.parseResult.rawValue
            rawText = entity.rawText
            possibleDuplicate = entity.possibleDuplicate
            createdAt = entity.createdAt
            kind = entity.kind?.rawValue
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

        func entity() throws -> Transaction {
            try Transaction(
                id: id,
                amount: amount.map(BackupFileV1.amount),
                date: date,
                categoryID: categoryID,
                note: note,
                status: BackupFileV1.value(status),
                source: BackupFileV1.value(source),
                parseResult: BackupFileV1.value(parseResult),
                rawText: rawText,
                possibleDuplicate: possibleDuplicate,
                createdAt: createdAt,
                kind: kind.map(BackupFileV1.value),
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

    /// A `Category` in the file.
    struct CategoryRecord: Codable {
        let id: UUID
        let name: String
        let origin: String
        let colorKey: String
        let symbolName: String
        let kind: String
        let presetKey: String?

        init(_ entity: Domain.Category) {
            id = entity.id
            name = entity.name
            origin = entity.origin.rawValue
            colorKey = entity.colorKey.rawValue
            symbolName = entity.symbolName
            kind = entity.kind.rawValue
            presetKey = entity.presetKey
        }

        func entity() throws -> Domain.Category {
            try Domain.Category(
                id: id,
                name: name,
                origin: BackupFileV1.value(origin),
                colorKey: BackupFileV1.value(colorKey),
                symbolName: symbolName,
                kind: BackupFileV1.value(kind),
                presetKey: presetKey
            )
        }
    }

    /// A `CategoryRule` in the file.
    struct CategoryRuleRecord: Codable {
        let id: UUID
        let label: String
        let kind: String
        let categoryID: UUID

        init(_ entity: CategoryRule) {
            id = entity.id
            label = entity.label
            kind = entity.kind.rawValue
            categoryID = entity.categoryID
        }

        func entity() throws -> CategoryRule {
            try CategoryRule(
                id: id,
                label: label,
                kind: BackupFileV1.value(kind),
                categoryID: categoryID
            )
        }
    }

    /// A `Wallet` in the file.
    struct WalletRecord: Codable {
        let id: UUID
        let name: String
        let type: String
        let presetKey: String?
        let colorKey: String
        let symbolName: String
        let openingBalance: String
        let balanceStartDate: Date
        let sourceAppNames: [String]

        init(_ entity: Wallet) {
            id = entity.id
            name = entity.name
            type = entity.type.rawValue
            presetKey = entity.presetKey
            colorKey = entity.colorKey.rawValue
            symbolName = entity.symbolName
            openingBalance = entity.openingBalance.description
            balanceStartDate = entity.balanceStartDate
            sourceAppNames = entity.sourceAppNames
        }

        func entity() throws -> Wallet {
            try Wallet(
                id: id,
                name: name,
                type: BackupFileV1.value(type),
                presetKey: presetKey,
                colorKey: BackupFileV1.value(colorKey),
                symbolName: symbolName,
                openingBalance: BackupFileV1.amount(openingBalance),
                balanceStartDate: balanceStartDate,
                sourceAppNames: sourceAppNames
            )
        }
    }

    /// A `Debt` in the file.
    struct DebtRecord: Codable {
        let id: UUID
        let name: String
        let remainingAmount: String
        let dueDate: Date
        let dueDay: Int
        let repeatsMonthly: Bool
        let monthlyInstallment: String?
        let createdAt: Date

        init(_ entity: Debt) {
            id = entity.id
            name = entity.name
            remainingAmount = entity.remainingAmount.description
            dueDate = entity.dueDate
            dueDay = entity.dueDay
            repeatsMonthly = entity.repeatsMonthly
            monthlyInstallment = entity.monthlyInstallment?.description
            createdAt = entity.createdAt
        }

        func entity() throws -> Debt {
            try Debt(
                id: id,
                name: name,
                remainingAmount: BackupFileV1.amount(remainingAmount),
                dueDate: dueDate,
                dueDay: dueDay,
                repeatsMonthly: repeatsMonthly,
                monthlyInstallment: monthlyInstallment.map(BackupFileV1.amount),
                createdAt: createdAt
            )
        }
    }

    /// A `DebtPayment` in the file.
    struct DebtPaymentRecord: Codable {
        let id: UUID
        let debtID: UUID
        let amount: String
        let paidAt: Date
        let dueDate: Date
        let nextDueDate: Date
        let recordedAt: Date

        init(_ entity: DebtPayment) {
            id = entity.id
            debtID = entity.debtID
            amount = entity.amount.description
            paidAt = entity.paidAt
            dueDate = entity.dueDate
            nextDueDate = entity.nextDueDate
            recordedAt = entity.recordedAt
        }

        func entity() throws -> DebtPayment {
            try DebtPayment(
                id: id,
                debtID: debtID,
                amount: BackupFileV1.amount(amount),
                paidAt: paidAt,
                dueDate: dueDate,
                nextDueDate: nextDueDate,
                recordedAt: recordedAt
            )
        }
    }

    /// A `MoneyOwed` in the file.
    struct MoneyOwedRecord: Codable {
        let id: UUID
        let name: String
        let remainingAmount: String
        let dueDate: Date?
        let createdAt: Date

        init(_ entity: MoneyOwed) {
            id = entity.id
            name = entity.name
            remainingAmount = entity.remainingAmount.description
            dueDate = entity.dueDate
            createdAt = entity.createdAt
        }

        func entity() throws -> MoneyOwed {
            try MoneyOwed(
                id: id,
                name: name,
                remainingAmount: BackupFileV1.amount(remainingAmount),
                dueDate: dueDate,
                createdAt: createdAt
            )
        }
    }

    /// A `FixedAsset` in the file.
    struct FixedAssetRecord: Codable {
        let id: UUID
        let name: String
        let value: String
        let valueDate: Date
        let purchasePrice: String?
        let createdAt: Date

        init(_ entity: FixedAsset) {
            id = entity.id
            name = entity.name
            value = entity.value.description
            valueDate = entity.valueDate
            purchasePrice = entity.purchasePrice?.description
            createdAt = entity.createdAt
        }

        func entity() throws -> FixedAsset {
            try FixedAsset(
                id: id,
                name: name,
                value: BackupFileV1.amount(value),
                valueDate: valueDate,
                purchasePrice: purchasePrice.map(BackupFileV1.amount),
                createdAt: createdAt
            )
        }
    }

    /// A `TransferPair` in the file.
    struct TransferPairRecord: Codable {
        let outgoingID: UUID
        let incomingID: UUID

        init(_ pair: TransferPair) {
            outgoingID = pair.outgoingID
            incomingID = pair.incomingID
        }

        var pair: TransferPair {
            TransferPair(outgoingID: outgoingID, incomingID: incomingID)
        }
    }
}

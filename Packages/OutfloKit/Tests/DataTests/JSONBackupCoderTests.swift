//
//  JSONBackupCoderTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Data
import Domain
import Foundation
import Testing

/// The backup file format: what it writes, what it reads and what it refuses.
struct JSONBackupCoderTests {
    private let coder = JSONBackupCoder()

    // MARK: - Reading what was written

    @Test func roundTripKeepsEverything() throws {
        #expect(try coder.decode(coder.encode(BackupFixtures.full)) == BackupFixtures.full)
    }

    @Test func emptyBackupRoundTrips() throws {
        let empty = Backup(
            records: OutfloRecords(), dismissedTransferPairs: [],
            exportedAt: BackupFixtures.full.exportedAt, appVersion: "1.0"
        )

        #expect(try coder.decode(coder.encode(empty)) == empty)
    }

    // MARK: - Version 1

    @Test func readsVersionOne() throws {
        #expect(try coder.decode(Foundation.Data(Self.versionOne.utf8)) == Self.versionOneBackup)
    }

    @Test func writesVersionTwoWithTheSameKeys() throws {
        let written = try Self.object(from: coder.encode(Self.versionOneBackup))
        var expected = try Self.object(from: Foundation.Data(Self.versionOne.utf8))
        expected["formatVersion"] = 2

        #expect(NSDictionary(dictionary: written) == NSDictionary(dictionary: expected))
    }

    /// Files already saved spell these out, so no case may be renamed or removed.
    @Test func everyVersionOneRawValueStillReads() {
        let colors = [
            "purple", "green", "orange", "blue", "yellow", "pink", "teal", "indigo", "magenta", "tan", "olive",
            "brown", "orchid", "plum", "fuchsia", "mint", "rosewood", "blush", "emerald", "stone", "tangerine",
            "pine", "violet", "cyan", "lilac", "sky", "mustard", "periwinkle", "mauve", "wine",
        ]

        #expect(colors.allSatisfy { CategoryColorKey(rawValue: $0) != nil })
        #expect(["expense", "income", "transfer", "adjustment"].allSatisfy { TransactionKind(rawValue: $0) != nil })
        #expect(["pending", "confirmed"].allSatisfy { TransactionStatus(rawValue: $0) != nil })
        #expect(["notification", "manual", "scan"].allSatisfy { TransactionSource(rawValue: $0) != nil })
        #expect(["ok", "unrecognized"].allSatisfy { ParseResult(rawValue: $0) != nil })
        #expect(["bca", "user", "preset"].allSatisfy { CategoryOrigin(rawValue: $0) != nil })
        #expect(["expense", "income"].allSatisfy { CategoryKind(rawValue: $0) != nil })
        #expect(["bank", "ewallet", "cash", "other"].allSatisfy { WalletType(rawValue: $0) != nil })
    }

    // MARK: - Refused files

    @Test(arguments: UnreadableFile.allCases)
    func refusesUnreadable(file: UnreadableFile) throws {
        let contents = try file.contents()

        #expect(throws: BackupError.unreadable) { try coder.decode(contents) }
    }

    @Test(arguments: [
        "transactions", "categories", "categoryRules", "wallets", "debts", "debtPayments", "moneyOwed", "fixedAssets",
    ])
    func refusesDuplicateIDs(kind: String) throws {
        var file = try Self.object(from: coder.encode(BackupFixtures.full))
        var records = try #require(file[kind] as? [Any])
        records.append(try #require(records.first))
        file[kind] = records
        let contents = try JSONSerialization.data(withJSONObject: file)

        #expect(throws: BackupError.unreadable) { try coder.decode(contents) }
    }

    /// An item with linked loans can store less than zero.
    @Test func negativeRecordedAmountRoundTrips() throws {
        let item = MoneyOwed(name: "Budi", remainingAmount: -500_000, createdAt: Date(timeIntervalSinceReferenceDate: 788_000_000))
        let backup = Backup(
            records: OutfloRecords(moneyOwed: [item]), dismissedTransferPairs: [],
            exportedAt: item.createdAt, appVersion: "1.0"
        )

        #expect(try coder.decode(coder.encode(backup)) == backup)
    }

    @Test func refusesNewerVersion() {
        let contents = Foundation.Data(#"{"app":"Outflo","formatVersion":3}"#.utf8)

        #expect(throws: BackupError.newerVersion) { try coder.decode(contents) }
    }

    // MARK: - Helpers

    private static func object(from contents: Foundation.Data) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: contents) as? [String: Any])
    }
}

// MARK: - Unreadable files

/// One way a file can be something Outflo must not restore.
enum UnreadableFile: CaseIterable {
    case empty, notJSON, emptyObject, otherApp, otherAppWithNewerVersion, missingApp, versionZero, cutInHalf
    case amountWithLetters, amountNotANumber, unknownStatus, unknownCategoryColor, missingList

    func contents() throws -> Foundation.Data {
        let text = switch self {
        case .empty: ""
        case .notJSON: "not json"
        case .emptyObject: "{}"
        case .otherApp: replacing(#""app": "Outflo""#, with: #""app": "Other""#)
        case .otherAppWithNewerVersion: #"{"app":"Other","formatVersion":3}"#
        case .missingApp: #"{"formatVersion":3}"#
        case .versionZero: replacing(#""formatVersion": 1"#, with: #""formatVersion": 0"#)
        case .cutInHalf: try halfOfAnExport()
        case .amountWithLetters: replacing(#""amount": "31000.5""#, with: #""amount": "12abc""#)
        case .amountNotANumber: replacing(#""amount": "31000.5""#, with: #""amount": "NaN""#)
        case .unknownStatus: replacing(#""status": "pending""#, with: #""status": "lost""#)
        case .unknownCategoryColor: replacing(#""colorKey": "orange""#, with: #""colorKey": "beige""#)
        case .missingList: replacing(#""debts":"#, with: #""loans":"#)
        }
        return Foundation.Data(text.utf8)
    }

    private func replacing(_ target: String, with replacement: String) -> String {
        JSONBackupCoderTests.versionOne.replacingOccurrences(of: target, with: replacement)
    }

    private func halfOfAnExport() throws -> String {
        let export = try JSONBackupCoder().encode(BackupFixtures.full)
        return String(decoding: export.prefix(export.count / 2), as: UTF8.self)
    }
}

// MARK: - Version 1 sample

extension JSONBackupCoderTests {
    // Never change this literal: it stands for files already saved, which must stay readable forever.
    // A new format gets its own version and its own literal.
    static let versionOne = """
    {
      "app": "Outflo",
      "formatVersion": 1,
      "exportedAt": 788000000.123456,
      "appVersion": "1.0",
      "transactions": [
        {
          "id": "00000000-0000-0000-0000-000000000001",
          "amount": "31000.5",
          "date": 788000001.25,
          "categoryID": "00000000-0000-0000-0000-000000000011",
          "note": "Lunch",
          "status": "pending",
          "source": "notification",
          "parseResult": "ok",
          "rawText": "You spent IDR 31,000.50.",
          "possibleDuplicate": true,
          "createdAt": 788000002.5,
          "kind": "transfer",
          "walletID": "00000000-0000-0000-0000-000000000031",
          "destinationWalletID": "00000000-0000-0000-0000-000000000032",
          "label": "Warung",
          "categoryGuessed": true,
          "possiblePromo": false,
          "counterpartRawText": "You received IDR 31,000.50.",
          "pairedRawText": "Payment of IDR 31,000.50 successful.",
          "pairedDate": 788000003.75
        },
        {
          "id": "00000000-0000-0000-0000-000000000002",
          "date": 788000004,
          "status": "confirmed",
          "source": "scan",
          "parseResult": "unrecognized",
          "possibleDuplicate": false,
          "createdAt": 788000005,
          "categoryGuessed": true,
          "possiblePromo": true
        }
      ],
      "categories": [
        {
          "id": "00000000-0000-0000-0000-000000000011",
          "name": "Salary",
          "origin": "preset",
          "colorKey": "orange",
          "symbolName": "banknote",
          "kind": "income",
          "presetKey": "salary"
        }
      ],
      "categoryRules": [
        {
          "id": "00000000-0000-0000-0000-000000000021",
          "label": "Kantor",
          "kind": "income",
          "categoryID": "00000000-0000-0000-0000-000000000011"
        }
      ],
      "wallets": [
        {
          "id": "00000000-0000-0000-0000-000000000031",
          "name": "BCA",
          "type": "bank",
          "presetKey": "bca",
          "colorKey": "blue",
          "symbolName": "building.columns",
          "openingBalance": "999999999999.55",
          "balanceStartDate": 788000006,
          "sourceAppNames": ["myBCA", "BCA mobile"]
        }
      ],
      "debts": [
        {
          "id": "00000000-0000-0000-0000-000000000041",
          "name": "Paylater",
          "remainingAmount": "1500000",
          "dueDate": 788000007,
          "dueDay": 31,
          "repeatsMonthly": true,
          "monthlyInstallment": "500000",
          "createdAt": 788000008
        }
      ],
      "debtPayments": [
        {
          "id": "00000000-0000-0000-0000-000000000051",
          "debtID": "00000000-0000-0000-0000-000000000041",
          "amount": "250000",
          "paidAt": 788000009,
          "dueDate": 788000010,
          "nextDueDate": 788000011,
          "recordedAt": 788000012
        }
      ],
      "moneyOwed": [
        {
          "id": "00000000-0000-0000-0000-000000000061",
          "name": "Budi",
          "remainingAmount": "75000",
          "dueDate": 788000013,
          "createdAt": 788000014
        }
      ],
      "fixedAssets": [
        {
          "id": "00000000-0000-0000-0000-000000000071",
          "name": "Motor",
          "value": "15000000",
          "valueDate": 788000015,
          "purchasePrice": "20000000",
          "createdAt": 788000016
        }
      ],
      "dismissedTransferPairs": [
        {
          "outgoingID": "00000000-0000-0000-0000-000000000001",
          "incomingID": "00000000-0000-0000-0000-000000000002"
        }
      ]
    }
    """

    /// What `versionOne` holds.
    static let versionOneBackup = Backup(
        records: OutfloRecords(
            transactions: [
                Transaction(
                    id: id(1), amount: Decimal(sign: .plus, exponent: -1, significand: 310_005), date: date(1.25),
                    categoryID: id(11), note: "Lunch", status: .pending, source: .notification, parseResult: .ok,
                    rawText: "You spent IDR 31,000.50.", possibleDuplicate: true, createdAt: date(2.5),
                    kind: .transfer, walletID: id(31), destinationWalletID: id(32), label: "Warung",
                    categoryGuessed: true, possiblePromo: false,
                    counterpartRawText: "You received IDR 31,000.50.",
                    pairedRawText: "Payment of IDR 31,000.50 successful.", pairedDate: date(3.75)
                ),
                Transaction(
                    id: id(2), amount: nil, date: date(4), status: .confirmed, source: .scan,
                    parseResult: .unrecognized, createdAt: date(5), kind: nil, categoryGuessed: true,
                    possiblePromo: true
                ),
            ],
            categories: [
                Domain.Category(
                    id: id(11), name: "Salary", origin: .preset, colorKey: .orange, symbolName: "banknote",
                    kind: .income, presetKey: "salary"
                ),
            ],
            categoryRules: [CategoryRule(id: id(21), label: "Kantor", kind: .income, categoryID: id(11))],
            wallets: [
                Wallet(
                    id: id(31), name: "BCA", type: .bank, presetKey: "bca", colorKey: .blue,
                    symbolName: "building.columns",
                    openingBalance: Decimal(sign: .plus, exponent: -2, significand: 99_999_999_999_955),
                    balanceStartDate: date(6), sourceAppNames: ["myBCA", "BCA mobile"]
                ),
            ],
            debts: [
                Debt(
                    id: id(41), name: "Paylater", remainingAmount: 1_500_000, dueDate: date(7), dueDay: 31,
                    repeatsMonthly: true, monthlyInstallment: 500_000, createdAt: date(8)
                ),
            ],
            debtPayments: [
                DebtPayment(
                    id: id(51), debtID: id(41), amount: 250_000, paidAt: date(9), dueDate: date(10),
                    nextDueDate: date(11), recordedAt: date(12)
                ),
            ],
            moneyOwed: [
                MoneyOwed(id: id(61), name: "Budi", remainingAmount: 75_000, dueDate: date(13), createdAt: date(14)),
            ],
            fixedAssets: [
                FixedAsset(
                    id: id(71), name: "Motor", value: 15_000_000, valueDate: date(15), purchasePrice: 20_000_000,
                    createdAt: date(16)
                ),
            ]
        ),
        dismissedTransferPairs: [TransferPair(outgoingID: id(1), incomingID: id(2))],
        exportedAt: date(0.123456),
        appVersion: "1.0"
    )

    /// A fixed ID ending in the digits of `number`, as `versionOne` writes it.
    private static func id(_ number: Int) -> UUID {
        let digits = String(number)
        let tail = String(repeating: "0", count: 12 - digits.count) + digits
        guard let id = UUID(uuidString: "00000000-0000-0000-0000-\(tail)") else {
            preconditionFailure("Not a UUID: \(tail)")
        }
        return id
    }

    private static func date(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: 788_000_000 + seconds)
    }
}

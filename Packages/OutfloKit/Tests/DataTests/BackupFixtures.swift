//
//  BackupFixtures.swift
//  DataTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation

/// Sample data for export and restore tests.
enum BackupFixtures {
    /// At least two of every record, with every optional field both nil and set.
    static let full = Backup(
        records: OutfloRecords(
            transactions: transactions,
            categories: categories,
            categoryRules: categoryRules,
            wallets: wallets,
            debts: debts,
            debtPayments: debtPayments,
            moneyOwed: moneyOwed,
            fixedAssets: fixedAssets
        ),
        dismissedTransferPairs: [TransferPair(outgoingID: id(1), incomingID: id(2))],
        exportedAt: date,
        appVersion: "1.0"
    )

    /// Records to replace those of `full`: of every kind, one ID stays with every other field changed, the rest are gone
    /// and one is new.
    static let replacement = OutfloRecords(
        transactions: [
            Transaction(
                id: id(1), amount: 12_345, date: date.addingTimeInterval(101), categoryID: id(14), note: "Changed note",
                status: .confirmed, source: .scan, parseResult: .unrecognized, rawText: "Changed text",
                possibleDuplicate: true, createdAt: date.addingTimeInterval(102), kind: .transfer, walletID: id(35),
                destinationWalletID: id(36), label: "Changed label", categoryGuessed: false, possiblePromo: true,
                counterpartRawText: "Changed counterpart", pairedRawText: "Changed pair",
                pairedDate: date.addingTimeInterval(103), moneyOwedID: id(61)
            ),
            Transaction(
                id: id(6), amount: 6_000, date: date.addingTimeInterval(104), status: .confirmed, source: .manual,
                parseResult: .ok, createdAt: date.addingTimeInterval(105)
            ),
        ],
        categories: [
            Domain.Category(
                id: id(11), name: "Bonus", origin: .preset, colorKey: .teal, symbolName: "gift", kind: .income,
                presetKey: "bonus"
            ),
            Domain.Category(id: id(14), name: "Pets", origin: .user, colorKey: .pink, symbolName: "pawprint"),
        ],
        categoryRules: [
            CategoryRule(id: id(21), label: "Klien", kind: .income, categoryID: id(14)),
            CategoryRule(id: id(23), label: "Petshop", kind: .expense, categoryID: id(11)),
        ],
        wallets: [
            Wallet(
                id: id(31), name: "OVO", type: .ewallet, presetKey: "ovo", colorKey: .orchid, symbolName: "iphone",
                openingBalance: 77_000, balanceStartDate: date.addingTimeInterval(106), sourceAppNames: ["OVO"]
            ),
            Wallet(
                id: id(35), name: "Jago", type: .bank, colorKey: .orange, symbolName: "building.columns",
                openingBalance: 88_000, balanceStartDate: date.addingTimeInterval(107)
            ),
        ],
        debts: [
            Debt(
                id: id(41), name: "Cicilan", remainingAmount: 900_000, dueDate: date.addingTimeInterval(108), dueDay: 7,
                repeatsMonthly: false, monthlyInstallment: 300_000, createdAt: date.addingTimeInterval(109)
            ),
            Debt(
                id: id(43), name: "Kartu", remainingAmount: 400_000, dueDate: date.addingTimeInterval(110), dueDay: 8,
                repeatsMonthly: true, createdAt: date.addingTimeInterval(111)
            ),
        ],
        debtPayments: [
            DebtPayment(
                id: id(51), debtID: id(43), amount: 125_000, paidAt: date.addingTimeInterval(112),
                dueDate: date.addingTimeInterval(113), nextDueDate: date.addingTimeInterval(114),
                recordedAt: date.addingTimeInterval(115)
            ),
            DebtPayment(
                id: id(53), debtID: id(41), amount: 135_000, paidAt: date.addingTimeInterval(116),
                dueDate: date.addingTimeInterval(117), nextDueDate: date.addingTimeInterval(118),
                recordedAt: date.addingTimeInterval(119)
            ),
        ],
        moneyOwed: [
            MoneyOwed(
                id: id(61), name: "Andi", remainingAmount: 45_000, dueDate: date.addingTimeInterval(120),
                createdAt: date.addingTimeInterval(121)
            ),
            MoneyOwed(id: id(63), name: "Rina", remainingAmount: 55_000, createdAt: date.addingTimeInterval(122)),
        ],
        fixedAssets: [
            FixedAsset(
                id: id(71), name: "Mobil", value: 90_000_000, valueDate: date.addingTimeInterval(123),
                purchasePrice: 120_000_000, createdAt: date.addingTimeInterval(124)
            ),
            FixedAsset(
                id: id(73), name: "Kamera", value: 6_500_000, valueDate: date.addingTimeInterval(125),
                createdAt: date.addingTimeInterval(126)
            ),
        ]
    )

    /// A date with a fraction of a second, so rounding would show. A record's other dates are offsets from it,
    /// so that swapped fields would show too.
    private static let date = Date(timeIntervalSinceReferenceDate: 788_000_000.123456)
    /// 999,999,999,999.55, built from integers because a decimal literal goes through `Double`.
    private static let largeAmount = Decimal(sign: .plus, exponent: -2, significand: 99_999_999_999_955)
    /// A category ID that no fixture category has.
    private static let deletedCategoryID = id(99)

    /// A fixed ID ending in `number`.
    private static func id(_ number: UInt8) -> UUID {
        UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, number))
    }

    // MARK: - Records

    /// One transaction of each kind, plus one whose kind could not be read.
    private static let transactions = [
        Transaction(
            id: id(1),
            amount: largeAmount,
            date: date,
            categoryID: id(11),
            note: "Makan siang 🍜\nbareng tim",
            status: .pending,
            source: .notification,
            parseResult: .ok,
            rawText: "You spent IDR 999,999,999,999.55 at Warung.",
            createdAt: date.addingTimeInterval(1),
            kind: .expense,
            walletID: id(31),
            label: "Warung",
            categoryGuessed: true,
            pairedRawText: "Payment of IDR 999,999,999,999.55 successful.",
            pairedDate: date.addingTimeInterval(2)
        ),
        Transaction(
            id: id(2),
            amount: 50_000,
            date: date,
            categoryID: deletedCategoryID,
            status: .confirmed,
            source: .manual,
            parseResult: .ok,
            possibleDuplicate: true,
            createdAt: date.addingTimeInterval(1),
            kind: .income,
            walletID: id(32)
        ),
        Transaction(
            id: id(3),
            amount: 200_000,
            date: date,
            status: .confirmed,
            source: .scan,
            parseResult: .ok,
            createdAt: date.addingTimeInterval(1),
            kind: .transfer,
            walletID: id(31),
            destinationWalletID: id(32),
            counterpartRawText: "You received IDR 200,000.00."
        ),
        Transaction(
            id: id(4),
            amount: -1_500,
            date: date,
            status: .confirmed,
            source: .manual,
            parseResult: .ok,
            createdAt: date.addingTimeInterval(1),
            kind: .adjustment,
            walletID: id(33)
        ),
        Transaction(
            id: id(5),
            amount: nil,
            date: date,
            status: .pending,
            source: .notification,
            parseResult: .unrecognized,
            rawText: "Promo!",
            createdAt: date.addingTimeInterval(1),
            kind: nil,
            possiblePromo: true
        ),
    ]

    /// One category of each origin.
    private static let categories = [
        Domain.Category(
            id: id(11), name: "Food & Beverage", origin: .bca, colorKey: .orange, symbolName: "fork.knife"
        ),
        Domain.Category(
            id: id(12), name: "Salary", origin: .preset, colorKey: .green, symbolName: "banknote",
            kind: .income, presetKey: "salary"
        ),
        Domain.Category(id: id(13), name: "Hobby", origin: .user, colorKey: .orchid, symbolName: "tag.fill"),
    ]

    /// One rule with an existing category and one with a deleted category.
    private static let categoryRules = [
        CategoryRule(id: id(21), label: "Warung", kind: .expense, categoryID: id(11)),
        CategoryRule(id: id(22), label: "Kantor", kind: .income, categoryID: deletedCategoryID),
    ]

    /// One wallet of each type.
    private static let wallets = [
        Wallet(
            id: id(31), name: "BCA", type: .bank, presetKey: "bca", colorKey: .blue, symbolName: "building.columns",
            openingBalance: largeAmount, balanceStartDate: date, sourceAppNames: ["myBCA", "BCA mobile"]
        ),
        Wallet(
            id: id(32), name: "GoPay", type: .ewallet, colorKey: .teal, symbolName: "iphone",
            openingBalance: 0, balanceStartDate: date
        ),
        Wallet(
            id: id(33), name: "Cash", type: .cash, colorKey: .green, symbolName: "banknote",
            openingBalance: 100_000, balanceStartDate: date
        ),
        Wallet(
            id: id(34), name: "Voucher", type: .other, colorKey: .pink, symbolName: "ticket",
            openingBalance: -5_000, balanceStartDate: date
        ),
    ]

    /// A monthly debt and a paid-off one-time debt.
    private static let debts = [
        Debt(
            id: id(41), name: "Paylater", remainingAmount: 1_500_000, dueDate: date.addingTimeInterval(3), dueDay: 31,
            repeatsMonthly: true, monthlyInstallment: 500_000, createdAt: date.addingTimeInterval(4)
        ),
        Debt(
            id: id(42), name: "Pinjaman", remainingAmount: 0, dueDate: date.addingTimeInterval(3), dueDay: 5,
            repeatsMonthly: false, createdAt: date.addingTimeInterval(4)
        ),
    ]

    /// Two payments on the monthly debt.
    private static let debtPayments = [
        DebtPayment(
            id: id(51), debtID: id(41), amount: 500_000, paidAt: date.addingTimeInterval(5),
            dueDate: date.addingTimeInterval(6), nextDueDate: date.addingTimeInterval(2_592_000),
            recordedAt: date.addingTimeInterval(7)
        ),
        DebtPayment(
            id: id(52), debtID: id(41), amount: 250_000, paidAt: date.addingTimeInterval(8),
            dueDate: date.addingTimeInterval(9), nextDueDate: date.addingTimeInterval(10),
            recordedAt: date.addingTimeInterval(11)
        ),
    ]

    /// One item with a return date and one without.
    private static let moneyOwed = [
        MoneyOwed(
            id: id(61), name: "Budi", remainingAmount: 75_000, dueDate: date.addingTimeInterval(12),
            createdAt: date.addingTimeInterval(13)
        ),
        MoneyOwed(id: id(62), name: "Sari", remainingAmount: 0, createdAt: date.addingTimeInterval(13)),
    ]

    /// One asset with a purchase price and one without.
    private static let fixedAssets = [
        FixedAsset(
            id: id(71), name: "Motor", value: 15_000_000, valueDate: date.addingTimeInterval(14),
            purchasePrice: 20_000_000, createdAt: date.addingTimeInterval(15)
        ),
        FixedAsset(
            id: id(72), name: "Laptop", value: 8_000_000, valueDate: date.addingTimeInterval(14),
            createdAt: date.addingTimeInterval(15)
        ),
    ]
}

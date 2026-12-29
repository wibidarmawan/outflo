//
//  TransactionFixtures.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
@testable import Domain

/// Builds test transactions with sensible defaults.
enum TransactionFixtures {
    static let referenceDate = Date(timeIntervalSince1970: 1_800_000_000)

    static func make(
        amount: Decimal? = 10_000,
        date: Date = referenceDate,
        categoryID: UUID? = nil,
        note: String? = nil,
        status: TransactionStatus = .pending,
        parseResult: ParseResult = .ok,
        possibleDuplicate: Bool = false,
        kind: TransactionKind? = .expense,
        walletID: UUID? = nil,
        destinationWalletID: UUID? = nil,
        source: TransactionSource = .notification,
        label: String? = nil,
        categoryGuessed: Bool = false,
        moneyOwedID: UUID? = nil
    ) -> Transaction {
        Transaction(
            amount: amount,
            date: date,
            categoryID: categoryID,
            note: note,
            status: status,
            source: source,
            parseResult: parseResult,
            rawText: "text",
            possibleDuplicate: possibleDuplicate,
            createdAt: referenceDate,
            kind: kind,
            walletID: walletID,
            destinationWalletID: destinationWalletID,
            label: label,
            categoryGuessed: categoryGuessed,
            moneyOwedID: moneyOwedID
        )
    }

    /// Gregorian calendar in Asia/Jakarta.
    static var jakartaCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta") ?? .gmt
        return calendar
    }

    /// A date in Asia/Jakarta, or the reference date if the components are invalid.
    static func jakarta(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        jakartaCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)) ?? referenceDate
    }

    /// Builds stored preset categories from `presets`.
    static func presetCategories(_ presets: [CategoryPreset]) -> [Domain.Category] {
        presets.map { preset in
            Domain.Category(
                name: preset.name,
                origin: .preset,
                colorKey: preset.colorKey,
                symbolName: preset.symbolName,
                kind: preset.kind,
                presetKey: preset.key
            )
        }
    }
}

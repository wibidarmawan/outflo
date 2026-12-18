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
        place: String? = nil,
        status: TransactionStatus = .pending,
        parseResult: ParseResult = .ok,
        possibleDuplicate: Bool = false
    ) -> Transaction {
        Transaction(
            amount: amount,
            date: date,
            categoryID: categoryID,
            place: place,
            status: status,
            source: .notification,
            parseResult: parseResult,
            rawText: "text",
            possibleDuplicate: possibleDuplicate,
            createdAt: referenceDate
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
}

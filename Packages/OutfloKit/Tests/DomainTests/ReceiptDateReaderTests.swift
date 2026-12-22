//
//  ReceiptDateReaderTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct ReceiptDateReaderTests {
    private static let now = TransactionFixtures.jakarta(2026, 12, 21, 20, 0)
    private let reader = ReceiptDateReader(calendar: TransactionFixtures.jakartaCalendar, now: { now })

    @Test func readsDayFirst() {
        #expect(reader.date(in: ["05/12/2026 09:00"]) == TransactionFixtures.jakarta(2026, 12, 5, 9, 0))
    }

    @Test func readsYearFirst() {
        #expect(reader.date(in: ["2026-12-05 09:00"]) == TransactionFixtures.jakarta(2026, 12, 5, 9, 0))
    }

    @Test func readsShortYearWithDots() {
        #expect(reader.date(in: ["21.12.26-12:31"]) == TransactionFixtures.jakarta(2026, 12, 21, 12, 31))
    }

    @Test func readsIndonesianMonthAndDotTime() {
        #expect(reader.date(in: ["21 Desember 2026, 12.31"]) == TransactionFixtures.jakarta(2026, 12, 21, 12, 31))
    }

    @Test func readsTimeOnNextRow() {
        #expect(reader.date(in: ["Tanggal 20/12/2026", "Jam 08:15"]) == TransactionFixtures.jakarta(2026, 12, 20, 8, 15))
    }

    @Test func readsTimeBeforeDate() {
        #expect(reader.date(in: ["08:15 20/12/2026"]) == TransactionFixtures.jakarta(2026, 12, 20, 8, 15))
    }

    @Test(arguments: [
        ("20/12/2026 02:31 PM", 14, 31), ("20/12/2026 02:31:10 pm", 14, 31), ("20/12/2026 02.31 P.M.", 14, 31),
        ("20/12/2026 09:05 AM", 9, 5), ("20/12/2026 12:10 AM", 0, 10), ("20/12/2026 12:10 PM", 12, 10),
        ("20/12/2026 14:31 PM", 14, 31),
    ])
    func readsTwelveHourTimes(row: String, hour: Int, minute: Int) {
        #expect(reader.date(in: [row]) == TransactionFixtures.jakarta(2026, 12, 20, hour, minute))
    }

    @Test(arguments: ["20 Des 26 12:31", "20-Dec-26 12:31", "20 Desember 26, 12.31"])
    func readsNamedMonthWithShortYear(row: String) {
        #expect(reader.date(in: [row]) == TransactionFixtures.jakarta(2026, 12, 20, 12, 31))
    }

    @Test func timeAfterNamedMonthIsNoYear() {
        #expect(reader.date(in: ["20 Des 12:31"]) == nil)
    }

    @Test func dateWithoutTime() {
        #expect(reader.date(in: ["21/12/2026"]) == Self.now)
        #expect(reader.date(in: ["20/12/2026"]) == TransactionFixtures.jakarta(2026, 12, 20, 12, 0))
    }

    @Test func skipsFutureDates() {
        let rows = ["Berlaku s/d 31/12/2026", "20/12/2026 10:00"]
        #expect(reader.date(in: rows) == TransactionFixtures.jakarta(2026, 12, 20, 10, 0))
    }

    @Test func readsSpacedDate() {
        #expect(reader.date(in: ["14. 09. 16- 06:46"]) == TransactionFixtures.jakarta(2016, 9, 14, 6, 46))
    }

    @Test func readsOneDigitDay() {
        #expect(reader.date(in: ["5-02-24 (17:32:01"]) == TransactionFixtures.jakarta(2024, 2, 5, 17, 32))
    }

    @Test func readsDoubledSeparator() {
        #expect(reader.date(in: ["04--12-21 (11:55:25)"]) == TransactionFixtures.jakarta(2021, 12, 4, 11, 55))
    }

    @Test func skipsRegistrationDate() {
        // A year that isn't in the future, so that only the keyword can rule it out.
        let rows = ["Tanggal Pengukuhan : 06-06-07", "20/12/2026"]
        #expect(reader.date(in: rows) == TransactionFixtures.jakarta(2026, 12, 20, 12, 0))
    }

    @Test func dateWithTimeWins() {
        let rows = ["19/12/2026", "Kasir 01", "20/12/2026 10:00"]
        #expect(reader.date(in: rows) == TransactionFixtures.jakarta(2026, 12, 20, 10, 0))
    }

    @Test func timeOfAnotherDateIsNotBorrowed() {
        let rows = ["19/12/2026", "20/12/2026 10:00"]
        #expect(reader.date(in: rows) == TransactionFixtures.jakarta(2026, 12, 20, 10, 0))
    }

    @Test func fallsBackToTheSystemDetector() {
        #expect(reader.date(in: ["December 20, 2026 10:00"]) == TransactionFixtures.jakarta(2026, 12, 20, 10, 0))
    }

    @Test(arguments: ["09:41", "31/02/2026", "Ref 2026122112345678", "NPWP 01.781.372.6-046.000", "TOTAL 1.002.500"])
    func otherNumbersAreNoDate(row: String) {
        #expect(reader.date(in: [row]) == nil)
    }
}

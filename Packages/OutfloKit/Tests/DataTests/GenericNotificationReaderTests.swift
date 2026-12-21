//
//  GenericNotificationReaderTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import Foundation
import Testing
@testable import Data

@Suite struct GenericNotificationReaderTests {
    private let reader = GenericNotificationReader()

    private func decimal(_ text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? -1
    }

    // MARK: - Amount

    @Test(arguments: [
        ("Pembayaran Rp1.250.000 berhasil", "1250000"),
        ("Pembayaran Rp 1.250.000,00 berhasil", "1250000"),
        ("You paid IDR 1,250,000.00", "1250000"),
        ("Bayar Rp. 25.000", "25000"),
        ("Paid IDR 10.00", "10"),
        ("Bayar Rp500", "500"),
        ("Bayar Rp12,5", "12.5"),
    ])
    func readsIndonesianAndEnglishAmounts(text: String, expected: String) {
        let suggestion = reader.read(text)
        #expect(suggestion.amount == decimal(expected))
    }

    @Test func ignoresBalanceAmounts() {
        #expect(reader.read("Pembayaran Rp50.000 berhasil. Sisa saldo Rp1.200.000").amount == 50_000)
        #expect(reader.read("Saldo: Rp1.200.000. Pembayaran Rp50.000").amount == 50_000)
        #expect(reader.read("Available balance IDR 900,000.00").amount == nil)
    }

    @Test func takesTheFirstAmount() {
        #expect(reader.read("Transfer ke Budi Rp100.000 biaya Rp2.500").amount == 100_000)
    }

    // MARK: - Direction

    @Test func readsDirection() {
        #expect(reader.read("Pembayaran Rp20.000 ke Toko A").kind == .expense)
        #expect(reader.read("Dana masuk Rp50.000 dari BUDI").kind == .income)
        #expect(reader.read("Transfer ke rekening Rp50.000 dari Budi").kind == nil)
        #expect(reader.read("Rp50.000").kind == nil)
        #expect(reader.read("Masukkan Rp50.000").kind == nil)
    }

    // MARK: - Label

    @Test func readsLabel() {
        #expect(reader.read("You paid IDR 20,000.00 at Kopi Kenangan.").label == "Kopi Kenangan")
        #expect(reader.read("Dana masuk Rp50.000 dari BUDI SANTOSO.").label == "BUDI SANTOSO")
        #expect(reader.read("Terima dari Budi Rp50.000").label == "Budi")
        #expect(reader.read("Pembayaran Rp20.000 berhasil").label == nil)
    }

    // MARK: - Promo

    @Test func flagsPromoText() {
        #expect(reader.read("Dapatkan cashback hingga Rp50.000!").possiblePromo == true)
        #expect(reader.read("Diskon s.d. Rp20.000").possiblePromo == true)
        #expect(reader.read("Pembayaran Rp20.000 berhasil").possiblePromo == false)
    }

    // MARK: - Amount Marker

    @Test func containsAmountNeedsAMarker() {
        #expect(reader.containsAmount("Rp 5") == true)
        #expect(reader.containsAmount("Kode OTP 123456") == false)
    }
}

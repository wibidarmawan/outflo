//
//  ExtractReceiptTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation
import Testing
@testable import Domain

@Suite struct ExtractReceiptTests {
    private static let now = TransactionFixtures.jakarta(2026, 12, 21, 20, 0)
    private let extract = ExtractReceipt(calendar: TransactionFixtures.jakartaCalendar, now: { now })

    // MARK: - Whole receipts

    @Test func readsShopReceipt() {
        let suggestion = extract(rows: [
            "TOKO MAJU JAYA",
            "Jl. Melawai Raya No. 12",
            "Telp 021-7201234",
            "21/12/2026 12:31",
            "INDOMIE GORENG 2 x 3.500 7.000",
            "AQUA 600ML 4.500",
            "SUBTOTAL 11.500",
            "PPN 11% 1.265",
            "TOTAL 12.765",
            "TUNAI 50.000",
            "KEMBALI 37.235",
        ])
        #expect(suggestion == ReceiptSuggestion(
            amount: 12_765,
            store: "TOKO MAJU JAYA",
            date: TransactionFixtures.jakarta(2026, 12, 21, 12, 31),
            categoryID: nil
        ))
    }

    @Test func emptyRowsGiveOnlyNow() {
        #expect(extract(rows: []) == ReceiptSuggestion(amount: nil, store: nil, date: Self.now, categoryID: nil))
    }

    // MARK: - Amount

    @Test func grandTotalBeatsTotal() {
        #expect(extract(rows: ["TOTAL 100.000", "GRAND TOTAL (INCL. PPN) 111.000"]).amount == 111_000)
        #expect(extract(rows: ["GRAND TOTAL (INCL. PPN) 111.000", "TOTAL 100.000"]).amount == 111_000)
    }

    @Test func ignoresCashAndChange() {
        #expect(extract(rows: ["KOPI 25.000", "TUNAI 100.000", "KEMBALI 75.000"]).amount == 25_000)
    }

    @Test func ignoresItemCountsAndPoints() {
        #expect(extract(rows: ["TOTAL 45.000", "TOTAL ITEM 3", "TOTAL POIN 1.250"]).amount == 45_000)
    }

    @Test func unreadableTotalStaysBlank() {
        #expect(extract(rows: ["ROTI 7.000", "TOTAL 12.76šîŚŘ"]).amount == nil)
        #expect(extract(rows: ["ROTI 7.000", "TOTAL Rp. 6.000.000ł"]).amount == nil)
        #expect(extract(rows: ["ROTI 7.000", "TOTAL 394. 20"]).amount == nil)
    }

    @Test func ignoresPhoneAndReferenceNumbers() {
        #expect(extract(rows: ["Ref 2026122112345678", "Telp 021-7201234", "Rp45.000"]).amount == 45_000)
        #expect(extract(rows: ["NPWP 01.337.994.6-092.000", "Rp45.000"]).amount == 45_000)
    }

    @Test func subtotalIsUsedWithoutTotal() {
        let rows = [
            "DESKRIPSI QTY HARGA TOTAL",
            "INDOMI GORENG 160 2.600 416.000",
            "Sub Total (Termasuk PPN) : 1.002.500",
            "TUNAI 1.100.000",
        ]
        #expect(extract(rows: rows).amount == 1_002_500)
    }

    @Test func totalBeatsSubtotal() {
        #expect(extract(rows: ["SUBTOTAL 11.500", "TOTAL 12.765"]).amount == 12_765)
    }

    @Test func unreadableSubtotalStaysBlank() {
        #expect(extract(rows: ["ROTI 7.000", "SUB TOTAL 12.76šîŚŘ"]).amount == nil)
    }

    @Test func readsKeywordsWithLookalikeLetters() {
        let total = "T\u{041E}\u{0422}\u{0410}L 45.000"
        let savings = "HE\u{041C}\u{0410}T 90.000"
        #expect(extract(rows: [total, savings]).amount == 45_000)
        #expect(extract(rows: ["KOPI 25.000", savings]).amount == 25_000)
    }

    @Test(arguments: ["TOTAL: 33, 900", "TOTAL: 33 . 900"])
    func readsAmountWithSpaceAroundSeparator(total: String) {
        #expect(extract(rows: [total, "TUNAI : 40,000"]).amount == 33_900)
    }

    @Test func readsPlainDigitsOnTotalRow() {
        #expect(extract(rows: ["TOTAL 45000"]).amount == 45_000)
    }

    @Test func plainDigitsElsewhereAreNoAmount() {
        #expect(extract(rows: ["KODE 45000"]).amount == nil)
    }

    @Test func readsAmountBelowLabel() {
        #expect(extract(rows: ["Total Bayar", "Rp45.000", "Biaya Admin Rp0"]).amount == 45_000)
    }

    // MARK: - Store

    @Test func skipsAddressReadWithWrongLetters() {
        #expect(extract(rows: ["JI. Melawai Raya No. 12", "WARUNG BU TINI"]).store == "WARUNG BU TINI")
    }

    // MARK: - Payment screenshots

    @Test func readsTransferScreenshot() {
        let suggestion = extract(rows: [
            "Transfer Berhasil",
            "21 Des 2026 12:31 WIB",
            "Penerima",
            "BUDI SANTOSO",
            "Jumlah Rp100.000",
        ])
        #expect(suggestion.amount == 100_000)
        #expect(suggestion.store == "BUDI SANTOSO")
        #expect(suggestion.date == TransactionFixtures.jakarta(2026, 12, 21, 12, 31))
    }

    @Test func recipientAccountNumberIsNoStore() {
        let rows = ["Transfer Berhasil", "Rekening Penerima 0000000000", "Penerima : BUDI SANTOSO"]
        #expect(extract(rows: rows).store == "BUDI SANTOSO")
    }

    // MARK: - Real receipts

    @Test func readsOwnerReceipt1() {
        let suggestion = extract(rows: ReceiptFixtures.receipt1)
        #expect(suggestion.amount == 1_002_500)
        #expect(suggestion.store == "PT LION SUPER INDO")
        #expect(suggestion.date == TransactionFixtures.jakarta(2021, 12, 4, 11, 55))
    }

    @Test func readsOwnerReceipt2() {
        // Vision couldn't read this store name, so only the amount and date are checked.
        let suggestion = extract(rows: ReceiptFixtures.receipt2)
        #expect(suggestion.amount == 33_900)
        #expect(suggestion.date == TransactionFixtures.jakarta(2016, 9, 14, 6, 46))
    }

    @Test func readsOwnerReceipt3() {
        // The paper says 6 February; Vision read the day as 5.
        let suggestion = extract(rows: ReceiptFixtures.receipt3)
        #expect(suggestion.amount == 394_800)
        #expect(suggestion.store == "PT LION SUPER INDO")
        #expect(suggestion.date == TransactionFixtures.jakarta(2024, 2, 5, 17, 32))
    }

    @Test func readsOwnerReceipt4() {
        let suggestion = extract(rows: ReceiptFixtures.receipt4)
        #expect(suggestion.amount == 200_000_000)
        #expect(suggestion.store == "TOKO ABANG")
        #expect(suggestion.date == TransactionFixtures.jakarta(2023, 1, 10, 10, 11))
    }

    @Test func readsBCATransferScreenshot() {
        let suggestion = extract(rows: ReceiptFixtures.receipt5)
        #expect(suggestion.amount == 150_000)
        #expect(suggestion.store == "BUDI SANTOSO")
        #expect(suggestion.date == TransactionFixtures.jakarta(2026, 12, 17, 13, 56))
    }

    @Test func readsBCAQRISScreenshot() {
        let suggestion = extract(rows: ReceiptFixtures.receipt6)
        #expect(suggestion.amount == 26_300)
        #expect(suggestion.store == "IDM INDOMARET D")
        #expect(suggestion.date == TransactionFixtures.jakarta(2026, 12, 21, 10, 58))
    }

    @Test func readsOwnerReceipt7() {
        let suggestion = extract(rows: ReceiptFixtures.receipt7)
        #expect(suggestion.amount == 26_300)
        #expect(suggestion.store == "PT.INDOMARCO PRISMATAMA")
        #expect(suggestion.date == TransactionFixtures.jakarta(2026, 12, 21, 10, 58))
    }
}

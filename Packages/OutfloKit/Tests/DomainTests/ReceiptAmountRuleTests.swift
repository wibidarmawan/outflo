//
//  ReceiptAmountRuleTests.swift
//  DomainTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation
import Testing
@testable import Domain

/// Rows that could put a wrong but believable amount in the form.
@Suite struct ReceiptAmountRuleTests {
    private func amount(_ rows: String...) -> Decimal? {
        ReceiptAmountReader().amount(in: rows)
    }

    // MARK: - Rows that aren't the total

    @Test(arguments: [
        "TOTAL DISCOUNT 5.000", "TOTAL DISC. 5.000", "TOTAL POTONGAN 5.000", "TOTAL VOUCHER 10.000",
        "TOTAL KEMBALIAN 5.000", "TOTAL TAX 4.500", "TOTAL SAVING 4.500", "TOTAL SAVINGS 4.500", "TOTAL DPP 40.541",
        "TOTAL POINTS 1.250", "TOTAL ITEMS 3", "TOTAL SALDO 90.000", "JUMLAH UANG 100.000", "TOTAL PCS 3",
    ])
    func laterDeductionKeepsTheTotal(row: String) {
        #expect(amount("TOTAL 45.000", row) == 45_000)
    }

    @Test func deductionBelowItsLabelKeepsTheTotal() {
        #expect(amount("Total", "Rp45.000", "Total Discount", "Rp5.000") == 45_000)
    }

    @Test(arguments: [
        "KEMBALIAN 75.000", "Bayar Rp 50.000", "DIBAYAR 50.000", "UANG DITERIMA 100.000",
        "Saldo GoPay Rp1.250.000", "Balance Rp1.250.000",
    ])
    func cashChangeAndBalanceAreNotTheLargestAmount(row: String) {
        #expect(amount("KOPI 25.000", row) == 25_000)
    }

    // MARK: - Unclear totals stay blank

    @Test(arguments: ["TOTAL 2 ITEM 85.000", "TOTAL QTY 2 85.000", "TOTAL TUNAI 85.000", "TOTAL PPN 85.000"])
    func unclearTotalIsNotReplacedByAnItemOrSubtotal(row: String) {
        #expect(amount("AYAM 60.000", "NASI 25.000", row) == nil)
        #expect(amount("SUBTOTAL 80.000", row) == nil)
    }

    @Test func tableHeadingAloneGivesNoLargestAmount() {
        #expect(amount("DESKRIPSI QTY HARGA TOTAL", "AYAM 60.000", "NASI 25.000") == nil)
    }

    @Test func halfReadTotalIsNotReplacedByAnotherTotal() {
        #expect(amount("TOTAL 100.000", "PPN 11.000", "GRAND TOTAL 111.0ů0") == nil)
        #expect(amount("TOTAL 5.000", "Total Belanja 40.6ů0") == nil)
        #expect(amount("TOTAL 40.0ů0", "JUMLAH 60.000") == nil)
    }

    @Test(arguments: [
        "TOTAL Rp 394. 20", "TOTAL Rp 12.76", "TOTAL 1 250.000", "TOTAL 1 250", "TOTAL Rp 45 000", "TOTAL 45 000",
        "TOTAL 2.500 12.76š", "TOTAL -5.000",
    ])
    func partialNumberStaysBlank(row: String) {
        #expect(amount("ROTI 7.000", row) == nil)
    }

    // MARK: - Real totals

    @Test(arguments: [
        "TOTAL (TERMASUK PPN) 95.000", "TOTAL (INC. PPN) 95.000", "TOTAL INCL. PPN 11% 95.000", "TOTAL TAX INCLUDED 95.000",
    ])
    func taxInclusiveTotalCounts(row: String) {
        #expect(amount("AYAM 60.000", "SUBTOTAL 85.000", row) == 95_000)
    }

    @Test func taxShareBesideTheTotalStaysBlank() {
        #expect(amount("GRAND TOTAL 111.000 (INCL. PPN 11.000)") == nil)
    }

    @Test(arguments: [
        ("TOTAL Rp45.000,-", 45_000), ("TOTAL Rp45000,-", 45_000), ("TOTAL Rp 45.000,00", 45_000), ("TOTAL IDR 10.00", 10),
        ("TOTAL 2 85.000", 85_000), ("TOTAL 2 Rp250.000", 250_000), ("TOTAL BAYAR Rp45.000 (3 item)", 45_000),
        ("TOTAL Rp500", 500),
    ] as [(String, Decimal)])
    func commonSpellingsOfATotalAreRead(row: String, expected: Decimal) {
        #expect(amount(row) == expected)
    }
}

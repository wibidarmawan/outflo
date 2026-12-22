//
//  ReceiptRules.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Words and limits for reading receipts (spec 6.5). Words match whole, ignoring case.
public enum ReceiptRules {
    // MARK: - Amount

    /// Words that mark the total, most trusted first.
    public static let totalKeywords = ["GRAND TOTAL", "TOTAL BAYAR", "TOTAL", "JUMLAH", "TAGIHAN", "AMOUNT"]
    /// Total words that count even on a row with an ignored word.
    public static let strongTotalKeywords = ["GRAND TOTAL", "TOTAL BAYAR"]
    /// Words that mark a subtotal, used only when there is no total.
    public static let subtotalKeywords = ["SUBTOTAL", "SUB TOTAL"]
    /// Words for tax.
    public static let taxKeywords = ["PAJAK", "PPN", "TAX"]
    /// Words that say the total already includes the tax.
    public static let inclusiveKeywords = ["TERMASUK", "INCL", "INC", "INCLUDE", "INCLUDED", "INCLUDING"]
    /// Words that leave open whether a row with a total word holds the total.
    public static let ambiguousKeywords = taxKeywords + ["TUNAI", "CASH", "ITEM", "ITEMS", "QTY"]
    /// Words on rows whose amount is taken off, handed back or not money spent.
    public static let deductionKeywords = [
        "KEMBALI", "KEMBALIAN", "CHANGE", "DISKON", "DISC", "DISCOUNT", "POTONGAN", "VOUCHER", "HEMAT", "SAVING", "SAVINGS",
        "DPP", "POIN", "POINT", "POINTS", "SALDO", "BALANCE", "UANG", "DITERIMA",
    ]
    /// Words on rows whose amount isn't what was paid.
    public static let ignoredKeywords = subtotalKeywords + ambiguousKeywords + deductionKeywords
    /// Words on rows that hold the cash handed over. They matter only when there is no total.
    public static let paymentKeywords = ["BAYAR", "DIBAYAR"]

    // MARK: - Store

    /// Words that show the image is a payment or transfer confirmation.
    public static let transferKeywords = ["Transfer Berhasil", "Successful", "Penerima", "Recipient"]
    /// Labels in front of the recipient's name.
    public static let recipientKeywords = [
        "Nama Penerima", "Penerima", "Recipient", "Beneficiary Name", "Payment to",
    ]
    /// Words on address and contact rows, with the ways Vision misreads "Jl.".
    public static let addressKeywords = [
        "JL", "JI", "J1", "JALAN", "RT", "RW", "KEC", "KEL", "TELP", "TLP", "NPWP", "WWW",
    ]
    /// Words on title rows that aren't a store name.
    public static let headingKeywords = [
        "STRUK", "NOTA", "RECEIPT", "INVOICE", "BERHASIL", "SUCCESS", "SUCCESSFUL",
    ]

    // MARK: - Date

    /// Words on rows whose date is the store's tax registration.
    public static let registrationKeywords = ["PENGUKUHAN"]
    /// A receipt and a notification this close together can be the same payment.
    public static let receiptMatchWindow: TimeInterval = 3 * 60 * 60
}

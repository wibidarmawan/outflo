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
    /// Words on rows whose amount isn't what was paid.
    public static let ignoredKeywords = subtotalKeywords + [
        "TUNAI", "CASH", "KEMBALI", "CHANGE", "DISKON", "PAJAK", "PPN", "POIN", "POINT", "ITEM", "QTY", "HEMAT",
    ]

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

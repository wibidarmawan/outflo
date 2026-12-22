//
//  ExtractReceipt.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Turns the text rows of a receipt or payment screenshot into a suggested expense (spec 6.5).
public struct ExtractReceipt: Sendable {
    private static let minimumNameLetters = 3
    private static let labelTrailingCharacters = CharacterSet(charactersIn: ":").union(.whitespaces)

    private let calendar: Calendar
    private let now: @Sendable () -> Date

    /// Creates the use case.
    public init(calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.calendar = calendar
        self.now = now
    }

    /// Returns what could be read. An unclear amount or store stays nil, and a missing date becomes now.
    public func callAsFunction(rows: [String]) -> ReceiptSuggestion {
        let rows = rows.map(LookalikeLetters.replaced)
        let amountReader = ReceiptAmountReader()
        let dateReader = ReceiptDateReader(calendar: calendar, now: now)
        return ReceiptSuggestion(
            amount: amountReader.amount(in: rows),
            store: recipient(in: rows) ?? storeName(in: rows, amountReader: amountReader, dateReader: dateReader),
            date: dateReader.date(in: rows) ?? now(),
            categoryID: nil
        )
    }

    // MARK: - Store

    /// The name after a recipient label, or on the next row when the label stands alone.
    private func recipient(in rows: [String]) -> String? {
        guard rows.contains(where: { KeywordText.containsAny(ReceiptRules.transferKeywords, in: $0) }) else { return nil }
        for keyword in ReceiptRules.recipientKeywords {
            for (index, row) in rows.enumerated() {
                guard let label = KeywordText.range(of: keyword, in: row) else { continue }
                let sameRow = row[label.upperBound...].trimmingCharacters(in: Self.labelTrailingCharacters)
                let nextRow = rows.dropFirst(index + 1).first ?? ""
                let name = sameRow.isEmpty ? nextRow.trimmingCharacters(in: .whitespaces) : sameRow
                if looksLikeName(name) { return name }
            }
        }
        return nil
    }

    /// The first row that reads like a name instead of an address, title, date or amount.
    private func storeName(
        in rows: [String],
        amountReader: ReceiptAmountReader,
        dateReader: ReceiptDateReader
    ) -> String? {
        let otherKeywords = ReceiptRules.addressKeywords + ReceiptRules.headingKeywords
        return rows
            .first { row in
                looksLikeName(row)
                    && !KeywordText.containsAny(otherKeywords, in: row)
                    && !dateReader.containsDate(row)
                    && !amountReader.containsAmount(row)
            }?
            .trimmingCharacters(in: .whitespaces)
    }

    private func looksLikeName(_ text: String) -> Bool {
        let letterCount = text.count(where: \.isLetter)
        return letterCount >= Self.minimumNameLetters && letterCount > text.count(where: \.isNumber)
    }
}

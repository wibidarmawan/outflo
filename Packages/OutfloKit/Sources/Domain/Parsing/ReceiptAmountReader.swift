//
//  ReceiptAmountReader.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Finds what was paid in the rows of a receipt. An unclear total gives nil instead of a guess.
struct ReceiptAmountReader {
    // MARK: - Constants

    /// Digits with an optional currency marker and no letter on either side, so half-read numbers don't match.
    private static let amountPattern = #"(?<![\p{L}\p{N}.,])((?:Rp|IDR)\.?\s*)?([0-9][0-9.,]*+)(?!\p{L})"#
    private static let groupedPattern = #"^[1-9][0-9]{0,2}(?:(?:\.[0-9]{3})+(?:,[0-9]{1,2})?|(?:,[0-9]{3})+(?:\.[0-9]{1,2})?)[.,]?$"#
    private static let plainPattern = #"^[0-9]{3,8}$"#
    private static let spacedSeparatorPattern = #"(?<=[0-9])\s?([.,])\s?(?=[0-9]{3}(?![0-9]))"#
    private static let separatorTemplate = "$1"

    private let amount = TextPattern(amountPattern)
    private let grouped = TextPattern(groupedPattern)
    private let plain = TextPattern(plainPattern)

    // MARK: - Reading

    /// Returns the amount paid, or nil when it isn't clear.
    func amount(in rows: [String]) -> Decimal? {
        let rows = rows.map(Self.joiningSpacedSeparators)
        let totalRows = rows.indices.filter { isTotalRow(rows[$0]) }
        if !totalRows.isEmpty {
            return ReceiptRules.totalKeywords.lazy
                .compactMap { keyword in
                    lastAmount(in: rows, at: totalRows.filter { KeywordText.containsAny([keyword], in: rows[$0]) })
                }
                .first
        }
        let subtotalRows = rows.indices.filter { KeywordText.containsAny(ReceiptRules.subtotalKeywords, in: rows[$0]) }
        if !subtotalRows.isEmpty {
            return lastAmount(in: rows, at: subtotalRows)
        }
        return rows
            .filter { !KeywordText.containsAny(ReceiptRules.ignoredKeywords, in: $0) }
            .flatMap { amounts(in: $0, allowsPlainDigits: false).map(\.value) }
            .max()
    }

    /// Whether `row` holds a readable amount outside a total.
    func containsAmount(_ row: String) -> Bool {
        !amounts(in: Self.joiningSpacedSeparators(row), allowsPlainDigits: false).isEmpty
    }

    // MARK: - Rows

    private func isTotalRow(_ row: String) -> Bool {
        if KeywordText.containsAny(ReceiptRules.strongTotalKeywords, in: row) { return true }
        return KeywordText.containsAny(ReceiptRules.totalKeywords, in: row)
            && !KeywordText.containsAny(ReceiptRules.ignoredKeywords, in: row)
    }

    private func lastAmount(in rows: [String], at indices: [Int]) -> Decimal? {
        indices.reversed().lazy.compactMap { labeledAmount(in: rows, at: $0) }.first
    }

    /// The amount on a labeled row, or below it when the label stands alone, as in screenshots.
    private func labeledAmount(in rows: [String], at index: Int) -> Decimal? {
        let row = rows[index]
        if row.contains(where: \.isNumber) {
            return amounts(in: row, allowsPlainDigits: true).last?.value
        }
        guard rows.indices.contains(index + 1) else { return nil }
        let nextRow = rows[index + 1].trimmingCharacters(in: .whitespaces)
        guard
            let only = amounts(in: nextRow, allowsPlainDigits: false).first,
            only.range == nextRow.startIndex..<nextRow.endIndex
        else {
            return nil
        }
        return only.value
    }

    // MARK: - Amounts

    private func amounts(in row: String, allowsPlainDigits: Bool) -> [(range: Range<String.Index>, value: Decimal)] {
        amount.matches(in: row).compactMap { match in
            guard let range = match[0], let digitsRange = match[2] else { return nil }
            let digits = String(row[digitsRange])
            let hasMarker = match[1] != nil
            let counts = hasMarker || grouped.isFound(in: digits) || (allowsPlainDigits && plain.isFound(in: digits))
            guard counts, let value = RupiahText.decimal(from: digits) else { return nil }
            return (range, value)
        }
    }

    /// Joins numbers that Vision split at a separator, as in "33, 900".
    private static func joiningSpacedSeparators(_ row: String) -> String {
        row.replacingOccurrences(of: spacedSeparatorPattern, with: separatorTemplate, options: .regularExpression)
    }
}

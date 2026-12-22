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
    private static let amountPattern = #"(?<![\p{L}\p{N}.,/-])((?:Rp|IDR)\.?\s*)?([0-9][0-9.,]*+)(?!\p{L})"#
    private static let groupedPattern = #"^[1-9][0-9]{0,2}(?:(?:\.[0-9]{3})+(?:,[0-9]{1,2})?|(?:,[0-9]{3})+(?:\.[0-9]{1,2})?)[.,]?$"#
    private static let plainPattern = #"^[1-9][0-9]{2,7}$"#
    /// Whole rupiah behind a marker; other decimals are a number that was cut off.
    private static let markedPattern = #"^[0-9]{1,8}(?:[.,]00)?$"#
    private static let spacedSeparatorPattern = #"(?<=[0-9])\s?([.,])\s?(?=[0-9]{3}(?![0-9]))"#
    private static let separatorTemplate = "$1"
    /// The dash after a round amount, as in "Rp45.000,-".
    private static let roundAmountEndingPattern = #"(?<=[0-9])[.,]\s?-+(?![0-9])"#
    /// A loose group before an amount that starts with three digits, as in "1 250.000".
    private static let splitBeforePattern = #"(?<![0-9.,])[0-9]{1,3}\s$"#
    private static let threeDigitStartPattern = #"^[0-9]{3}(?![0-9])"#
    /// More digits than this after or without an amount mean a number that couldn't be read, not a count.
    private static let maximumCountDigits = 2

    // MARK: - Types

    private struct Amount {
        let range: Range<String.Index>
        let value: Decimal
        /// True with a currency marker or thousands separators; false for plain digits.
        let isFormatted: Bool
        let hasMarker: Bool
    }

    /// What a row with a total label says.
    private enum LabeledAmount {
        case readable(Decimal)
        /// It holds a number that can't be trusted.
        case unreadable
        /// It is only a label, a heading or a count.
        case absent
    }

    private let amount = TextPattern(amountPattern)
    private let grouped = TextPattern(groupedPattern)
    private let plain = TextPattern(plainPattern)
    private let marked = TextPattern(markedPattern)
    private let splitBefore = TextPattern(splitBeforePattern)
    private let threeDigitStart = TextPattern(threeDigitStartPattern)

    // MARK: - Reading

    /// Returns the amount paid, or nil when it isn't clear.
    func amount(in rows: [String]) -> Decimal? {
        let rows = rows.map(Self.normalized)
        let totalRows = rows.indices.filter { isTotalRow(rows[$0]) }
        if !totalRows.isEmpty {
            let rowsByTrust = ReceiptRules.totalKeywords.flatMap { keyword in
                totalRows.reversed().filter { KeywordText.containsAny([keyword], in: rows[$0]) }
            }
            return firstAmount(in: rows, at: rowsByTrust)
        }
        guard !rows.contains(where: isUnclearTotalRow) else { return nil }

        let subtotalRows = rows.indices.filter { isSubtotalRow(rows[$0]) }
        if !subtotalRows.isEmpty {
            return firstAmount(in: rows, at: subtotalRows.reversed())
        }
        // A total word without a usable total, such as a table heading, means the total was missed.
        guard !rows.contains(where: { KeywordText.containsAny(ReceiptRules.totalKeywords, in: $0) }) else { return nil }
        return largestAmount(in: rows)
    }

    /// Whether `row` holds a readable amount outside a total.
    func containsAmount(_ row: String) -> Bool {
        amounts(in: Self.normalized(row)).contains(where: \.isFormatted)
    }

    /// The first readable amount, unless a row before it holds a number that can't be trusted.
    private func firstAmount(in rows: [String], at indices: [Int]) -> Decimal? {
        for index in indices {
            switch labeledAmount(in: rows, at: index) {
            case .readable(let value): return value
            case .unreadable: return nil
            case .absent: continue
            }
        }
        return nil
    }

    private func largestAmount(in rows: [String]) -> Decimal? {
        let otherKeywords = ReceiptRules.ignoredKeywords + ReceiptRules.paymentKeywords
        return rows
            .filter { !KeywordText.containsAny(otherKeywords, in: $0) }
            .flatMap { amounts(in: $0).filter(\.isFormatted).map(\.value) }
            .max()
    }

    // MARK: - Rows

    private func isTotalRow(_ row: String) -> Bool {
        if KeywordText.containsAny(ReceiptRules.strongTotalKeywords, in: row) { return true }
        guard KeywordText.containsAny(ReceiptRules.totalKeywords, in: row) else { return false }
        let includesTax = KeywordText.containsAny(ReceiptRules.taxKeywords, in: row)
            && KeywordText.containsAny(ReceiptRules.inclusiveKeywords, in: row)
        let ignoredKeywords = ReceiptRules.ignoredKeywords.filter { !includesTax || !ReceiptRules.taxKeywords.contains($0) }
        return !KeywordText.containsAny(ignoredKeywords, in: row)
    }

    private func isSubtotalRow(_ row: String) -> Bool {
        KeywordText.containsAny(ReceiptRules.subtotalKeywords, in: row)
    }

    /// Whether `row` may hold the total or something else, such as "TOTAL 2 ITEM 85.000" or "TOTAL TUNAI 85.000".
    private func isUnclearTotalRow(_ row: String) -> Bool {
        KeywordText.containsAny(ReceiptRules.totalKeywords, in: row)
            && !isSubtotalRow(row)
            && !KeywordText.containsAny(ReceiptRules.deductionKeywords, in: row)
            && amounts(in: row).contains(where: \.isFormatted)
    }

    /// The last amount on a labeled row, or the one below it when the label stands alone, as in screenshots.
    private func labeledAmount(in rows: [String], at index: Int) -> LabeledAmount {
        let row = rows[index]
        guard row.contains(where: \.isNumber) else {
            return amountBelowLabel(in: rows, at: index).map(LabeledAmount.readable) ?? .absent
        }
        let allAmounts = amounts(in: row)
        let formattedAmounts = allAmounts.filter(\.isFormatted)
        guard digitCount(in: row) > Self.maximumCountDigits || !formattedAmounts.isEmpty else {
            return .absent
        }
        // "111.000 (INCL. PPN 11.000)": the last amount is the tax.
        let namesTaxShare = formattedAmounts.count > 1 && KeywordText.containsAny(ReceiptRules.taxKeywords, in: row)
        guard
            !namesTaxShare,
            let last = formattedAmounts.last ?? allAmounts.last,
            !isPartOfSplitNumber(last, in: row),
            digitCount(in: row[last.range.upperBound...]) <= Self.maximumCountDigits
        else {
            return .unreadable
        }
        return .readable(last.value)
    }

    private func amountBelowLabel(in rows: [String], at index: Int) -> Decimal? {
        guard rows.indices.contains(index + 1) else { return nil }
        let nextRow = rows[index + 1].trimmingCharacters(in: .whitespaces)
        guard
            let only = amounts(in: nextRow).first,
            only.isFormatted,
            only.range == nextRow.startIndex..<nextRow.endIndex
        else {
            return nil
        }
        return only.value
    }

    // MARK: - Amounts

    private func amounts(in row: String) -> [Amount] {
        amount.matches(in: row).compactMap { match in
            guard let range = match[0], let digitsRange = match[2] else { return nil }
            let digits = String(row[digitsRange])
            let hasMarker = match[1] != nil
            let isFormatted = grouped.isFound(in: digits) || (hasMarker && marked.isFound(in: digits))
            guard isFormatted || plain.isFound(in: digits), let value = RupiahText.decimal(from: digits) else { return nil }
            return Amount(range: range, value: value, isFormatted: isFormatted, hasMarker: hasMarker)
        }
    }

    /// Whether a loose group of digits before `amount` belongs to it, as in "TOTAL 1 250.000".
    private func isPartOfSplitNumber(_ amount: Amount, in row: String) -> Bool {
        !amount.hasMarker
            && threeDigitStart.isFound(in: String(row[amount.range]))
            && splitBefore.isFound(in: String(row[..<amount.range.lowerBound]))
    }

    private func digitCount(in text: some StringProtocol) -> Int {
        text.count(where: \.isNumber)
    }

    /// Joins numbers that Vision split at a separator, as in "33, 900", and drops the dash of a round amount.
    private static func normalized(_ row: String) -> String {
        row
            .replacingOccurrences(of: spacedSeparatorPattern, with: separatorTemplate, options: .regularExpression)
            .replacingOccurrences(of: roundAmountEndingPattern, with: "", options: .regularExpression)
    }
}

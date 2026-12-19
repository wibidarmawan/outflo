//
//  TransactionRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// One transaction: icon chip, category with the amount, the note on one line, then a pending mark and the date.
struct TransactionRow: View {
    // MARK: - Constants

    /// Day and time, for lists that span days.
    static let dayAndTime = Date.FormatStyle.dateTime.day().month(.abbreviated).hour().minute()
    /// Time only, for lists already grouped by day.
    static let timeOnly = Date.FormatStyle.dateTime.hour().minute()

    /// What the first line of the row names.
    enum Headline {
        /// The category name; for lists that mix categories.
        case category
        /// The note, or the date when there is none; for lists of one category.
        case note
    }

    // MARK: - Properties

    private let transaction: Domain.Transaction
    private let category: Domain.Category?
    private let dateFormat: Date.FormatStyle
    private let headline: Headline
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the amount moves under the text instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates a row.
    /// - Parameters:
    ///   - dateFormat: `dayAndTime` by default; `timeOnly` under a day header.
    ///   - headline: `.category` by default; `.note` when the screen title already names the category.
    init(
        transaction: Domain.Transaction,
        category: Domain.Category?,
        dateFormat: Date.FormatStyle = TransactionRow.dayAndTime,
        headline: Headline = .category
    ) {
        self.transaction = transaction
        self.category = category
        self.dateFormat = dateFormat
        self.headline = headline
    }

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            CategoryIcon(category: category)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if headline == .note && transaction.amount != nil {
                    noteHeadlineLines
                } else {
                    categoryHeadlineLines(language: language)
                }
            }
            if !isStacked {
                Spacer(minLength: 8)
            }
            amountText(language: language)
                .fontWeight(.medium)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Subviews

    @ViewBuilder
    private func categoryHeadlineLines(language: AppLanguage) -> some View {
        title(language: language)
            .lineLimit(1)
        if let note = transaction.note {
            Text(verbatim: note)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        TransactionDateLine(transaction: transaction, dateFormat: dateFormat)
    }

    @ViewBuilder
    private var noteHeadlineLines: some View {
        if let note = transaction.note {
            Text(verbatim: note)
                .lineLimit(1)
            TransactionDateLine(transaction: transaction, dateFormat: dateFormat)
        } else {
            TransactionDateLine(transaction: transaction, dateFormat: dateFormat, isHeadline: true)
        }
    }

    @ViewBuilder
    private func title(language: AppLanguage) -> some View {
        if transaction.amount == nil {
            NeedsCheckLabel()
        } else {
            Text(CategoryDisplayName.name(for: category, language: language))
        }
    }

    @ViewBuilder
    private func amountText(language: AppLanguage) -> some View {
        if let amount = transaction.amount {
            Text(MoneyFormatter.string(amount, language: language))
        } else {
            Text(verbatim: "—")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Date line

/// A yellow warning triangle for a pending (unconfirmed) transaction, then its date, in footnote gray.
/// A row without an amount already shows the "Needs a check" triangle, so it gets no second one.
private struct TransactionDateLine: View {
    // MARK: - Constants

    /// The same triangle as "Needs a check", so every row that wants the owner's attention looks alike (owner's pick).
    private static let pendingSymbol = NeedsCheckLabel.symbolName

    // MARK: - Properties

    let transaction: Domain.Transaction
    let dateFormat: Date.FormatStyle
    /// Body text in the primary color, for a row whose first line is its date.
    var isHeadline = false

    // MARK: - Body

    var body: some View {
        HStack(spacing: 4) {
            if transaction.status == .pending && transaction.amount != nil {
                Image(systemName: Self.pendingSymbol)
                    .foregroundStyle(.yellow)
                    .accessibilityLabel(Text("transactions.pending"))
            }
            Text(transaction.date, format: dateFormat)
                .foregroundStyle(isHeadline ? .primary : .secondary)
        }
        .font(isHeadline ? .body : .footnote)
    }
}

//
//  ReviewRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// One Review queue row: category with the amount, the note (or "+ Add note") and the date; unrecognized rows show the raw text.
struct ReviewRow: View {
    // MARK: - Properties

    let transaction: Domain.Transaction
    let category: Domain.Category?
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the amount moves under the text instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        Group {
            if transaction.parseResult == .unrecognized {
                unrecognizedContent
            } else {
                recognizedContent
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Subviews

    private var unrecognizedContent: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) {
                NeedsCheckLabel()
                    .font(.headline)
                Spacer(minLength: 8)
                if let amount = transaction.amount {
                    Text(MoneyFormatter.string(amount, language: language))
                        .fontWeight(.medium)
                        .monospacedDigit()
                }
            }
            if let rawText = transaction.rawText {
                Text(verbatim: rawText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            dateText
            duplicateLabel
        }
        .padding(.vertical, 2)
    }

    private var recognizedContent: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            CategoryIcon(category: category)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(CategoryDisplayName.name(for: category, language: language))
                    .lineLimit(1)
                noteText
                dateText
                duplicateLabel
            }
            if !isStacked {
                Spacer(minLength: 8)
            }
            Text(MoneyFormatter.string(transaction.amount ?? 0, language: language))
                .fontWeight(.medium)
                .monospacedDigit()
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var noteText: some View {
        if let note = transaction.note {
            Text(verbatim: note)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        } else {
            // An HStack, not a Label: List gives a Label's icon its own column, far from the text.
            HStack(spacing: 4) {
                Image(systemName: "plus")
                Text("review.addNote")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    /// "Possible duplicate" for rows whose text arrived twice within the duplicate window, recognized or not.
    @ViewBuilder
    private var duplicateLabel: some View {
        if transaction.possibleDuplicate {
            NeedsCheckLabel("review.possibleDuplicate")
                .font(.footnote)
        }
    }

    /// Every Review row is pending, so the date goes without the pending marker.
    private var dateText: some View {
        Text(transaction.date, format: TransactionRow.dayAndTime)
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    // MARK: - Helpers

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }
}

//
//  ReviewRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// One Review queue row: category (or transfer) with the amount, the note (or "+ Add note"), the date and the wallet;
/// unrecognized rows show the raw text.
struct ReviewRow: View {
    // MARK: - Properties

    let transaction: Domain.Transaction
    let category: Domain.Category?
    /// Every wallet by id, for the wallet name and a transfer's title; empty hides them.
    let wallets: [UUID: Wallet]
    /// True when the row should show the own-transfer prompt.
    var showsOwnTransferMark = false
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
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let headerLayout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .top))
        return VStack(alignment: .leading, spacing: 2) {
            headerLayout {
                NeedsCheckLabel()
                    .font(.headline)
                if !isStacked {
                    Spacer(minLength: 8)
                }
                if let amount = transaction.amount {
                    Text(verbatim: TransactionRow.amountString(amount, kind: transaction.kind, language: language))
                        .accessibilityLabel(Text(verbatim: TransactionRow.spokenAmountString(amount, kind: transaction.kind, language: language)))
                        .fontWeight(.medium)
                        .monospacedDigit()
                } else {
                    Text(verbatim: "—")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            if let rawText = transaction.rawText {
                Text(verbatim: rawText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            dateText
            reviewMarks
        }
        .padding(.vertical, 2)
    }

    private var recognizedContent: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            leadingIcon
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                title
                    .lineLimit(1)
                noteText
                dateText
                reviewMarks
            }
            if !isStacked {
                Spacer(minLength: 8)
            }
            Text(verbatim: TransactionRow.amountString(transaction.amount ?? 0, kind: transaction.kind, language: language))
                .accessibilityLabel(
                    Text(verbatim: TransactionRow.spokenAmountString(transaction.amount ?? 0, kind: transaction.kind, language: language))
                )
                .fontWeight(.medium)
                .monospacedDigit()
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var leadingIcon: some View {
        if let symbolName = TransactionRow.kindSymbolName(for: transaction.kind) {
            KindIcon(symbolName: symbolName)
        } else {
            CategoryIcon(category: category)
        }
    }

    @ViewBuilder
    private var title: some View {
        switch transaction.kind {
        case .transfer:
            Text(verbatim: TransactionRow.transferTitle(for: transaction, wallets: wallets, language: language))
        case .adjustment:
            Text("transactions.adjustment")
        case .expense, .income, nil:
            Text(CategoryDisplayName.name(for: category, language: language))
        }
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

    /// Warning marks shown in footnote size for rows that still need the owner's input.
    @ViewBuilder
    private var reviewMarks: some View {
        if transaction.parseResult == .unrecognized && transaction.amount != nil {
            NeedsCheckLabel("review.notCounted")
                .font(.footnote)
        }
        if transaction.kind == nil {
            NeedsCheckLabel("review.chooseKind")
                .font(.footnote)
        }
        if transaction.walletID == nil {
            NeedsCheckLabel("review.noWallet")
                .font(.footnote)
        }
        if transaction.possibleDuplicate {
            NeedsCheckLabel("review.possibleDuplicate")
                .font(.footnote)
        }
        if transaction.categoryGuessed {
            NeedsCheckLabel("review.categoryGuessed")
                .font(.footnote)
        }
        if showsOwnTransferMark {
            NeedsCheckLabel("review.ownTransfer")
                .font(.footnote)
        }
    }

    /// Every Review row is pending, so the date goes without the pending marker; the wallet follows it.
    private var dateText: some View {
        HStack(spacing: 4) {
            Text(transaction.date, format: TransactionRow.dayAndTime)
            if let walletName = TransactionRow.dateLineWalletName(for: transaction, wallets: wallets, language: language) {
                Text(verbatim: TransactionRow.walletSeparator + walletName)
                    .lineLimit(1)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    // MARK: - Helpers

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }
}

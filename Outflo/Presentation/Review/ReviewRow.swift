//
//  ReviewRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// One Review queue card: category (or transfer) with the amount, the note (or "+ Add note"), the date and the wallet;
/// unrecognized rows show the raw text.
struct ReviewRow: View {
    // MARK: - Constants

    private static let iconSize: CGFloat = 40
    private static let lineSpacing: CGFloat = 2
    /// Lets a very long amount shrink instead of losing its last digits.
    private static let amountMinimumScale: CGFloat = 0.6

    // MARK: - Properties

    let transaction: Domain.Transaction
    let category: Domain.Category?
    /// Every wallet by id, for the wallet name and a transfer's title; empty hides them.
    let wallets: [UUID: Wallet]
    /// True when the row should show the own-transfer prompt.
    var showsOwnTransferMark = false
    /// The least room worth sharing a line with an amount.
    @ScaledMetric(relativeTo: .body) private var minimumNameWidth: CGFloat = 110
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
        VStack(alignment: .leading, spacing: Self.lineSpacing) {
            titleLine {
                NeedsCheckLabel()
                    .labelStyle(CompactLabelStyle())
            }
            if let rawText = transaction.rawText {
                Text(verbatim: rawText)
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
                    .lineLimit(1)
            }
            dateText
            reviewMarks
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var recognizedContent: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            leadingIcon
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Self.lineSpacing) {
                titleLine { title }
                noteText
                dateText
                reviewMarks
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The name and the amount, stacked when a long amount leaves the name too little room.
    /// The lines below get the card's whole width, so the amount never cuts the wallet.
    private func titleLine(@ViewBuilder name: () -> some View) -> some View {
        let nameText = name()
            .foregroundStyle(Color(.ink))
            .fixedSize(horizontal: false, vertical: true)
        let stacked = VStack(alignment: .leading, spacing: Self.lineSpacing) {
            nameText
            amountText
        }
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        nameText
                            .frame(idealWidth: minimumNameWidth, maxWidth: .infinity, alignment: .leading)
                        amountText
                            .layoutPriority(1)
                    }
                    stacked
                }
            }
        }
        .font(.body.weight(.semibold))
        .monospacedDigit()
    }

    @ViewBuilder
    private var amountText: some View {
        if let amount = transaction.amount {
            Text(verbatim: TransactionRow.amountString(amount, kind: transaction.kind, language: language))
                .lineLimit(1)
                .minimumScaleFactor(Self.amountMinimumScale)
                .foregroundStyle(transaction.kind == .income ? Color(.incomeText) : Color(.ink))
                .accessibilityLabel(Text(verbatim: TransactionRow.spokenAmountString(amount, kind: transaction.kind, language: language)))
        } else {
            Text(verbatim: "—")
                .foregroundStyle(Color(.inkSecondary))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var leadingIcon: some View {
        if let symbolName = TransactionRow.kindSymbolName(for: transaction.kind) {
            KindIcon(symbolName: symbolName, size: Self.iconSize)
        } else {
            CategoryIcon(category: category, size: Self.iconSize)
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
                .foregroundStyle(Color(.inkSecondary))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
        } else {
            // An HStack, not a Label: List gives a Label's icon its own column, far from the text.
            HStack(spacing: 4) {
                Image(systemName: "plus")
                Text("review.addNote")
            }
            .font(.subheadline)
            .foregroundStyle(Color(.inkSecondary))
        }
    }

    /// Warning marks for rows that still need the owner's input.
    private var reviewMarks: some View {
        Group {
            if transaction.parseResult == .unrecognized && transaction.amount != nil {
                NeedsCheckLabel("review.notCounted")
            }
            if transaction.kind == nil {
                NeedsCheckLabel("review.chooseKind")
            }
            if transaction.walletID == nil {
                NeedsCheckLabel("review.noWallet")
            }
            if transaction.possibleDuplicate {
                NeedsCheckLabel("review.possibleDuplicate")
            }
            if transaction.categoryGuessed {
                NeedsCheckLabel("review.categoryGuessed")
            }
            if showsOwnTransferMark {
                NeedsCheckLabel("review.ownTransfer")
            }
        }
        .labelStyle(CompactLabelStyle())
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Color(.attention))
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Every Review row is pending, so the date goes without the pending marker; the wallet follows it.
    private var dateText: some View {
        Text(verbatim: TransactionRow.dateAndWallet(
            transaction.date,
            format: TransactionRow.dayAndTime,
            walletName: TransactionRow.dateLineWalletName(for: transaction, wallets: wallets, language: language),
            locale: locale
        ))
        .font(.subheadline)
        .foregroundStyle(Color(.inkSecondary))
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Helpers

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }
}

// MARK: - Label style

/// Keeps a label's symbol beside its text; a List gives it a column of its own.
private struct CompactLabelStyle: LabelStyle {
    private static let spacing: CGFloat = 5

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
            configuration.icon
                .accessibilityHidden(true)
            configuration.title
        }
    }
}

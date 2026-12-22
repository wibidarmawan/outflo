//
//  TransactionRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// One transaction: icon chip, category with the amount, the note on one line, then a pending mark, the date and the wallet.
struct TransactionRow: View {
    // MARK: - Constants

    /// Day and time, for lists that span days.
    static let dayAndTime = Date.FormatStyle.dateTime.day().month(.abbreviated).hour().minute()
    /// Time only, for lists already grouped by day.
    static let timeOnly = Date.FormatStyle.dateTime.hour().minute()
    /// Comes before the wallet name on the date line ("10:30 · BCA").
    static let walletSeparator = "· "
    private static let transferSymbol = "arrow.left.arrow.right"
    private static let adjustmentSymbol = "slider.horizontal.3"
    private static let transferArrow = " → "
    private static let plusSign = "+"
    /// The typographic minus (U+2212), which lines up with the plus sign in tabular digits.
    private static let minusSign = "\u{2212}"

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
    private let wallets: [UUID: Wallet]
    private let dateFormat: Date.FormatStyle
    private let headline: Headline
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the amount moves under the text instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates a row.
    /// - Parameters:
    ///   - wallets: every wallet by id, for the wallet name and a transfer's title; empty hides them.
    ///   - dateFormat: `dayAndTime` by default; `timeOnly` under a day header.
    ///   - headline: `.category` by default; `.note` when the screen title already names the category.
    init(
        transaction: Domain.Transaction,
        category: Domain.Category?,
        wallets: [UUID: Wallet] = [:],
        dateFormat: Date.FormatStyle = TransactionRow.dayAndTime,
        headline: Headline = .category
    ) {
        self.transaction = transaction
        self.category = category
        self.wallets = wallets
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
            leadingIcon
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if headline == .note && transaction.amount != nil {
                    noteHeadlineLines(language: language)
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
    private var leadingIcon: some View {
        if let symbolName = Self.kindSymbolName(for: transaction.kind) {
            KindIcon(symbolName: symbolName)
        } else {
            CategoryIcon(category: category)
        }
    }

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
        dateLine(language: language)
    }

    @ViewBuilder
    private func noteHeadlineLines(language: AppLanguage) -> some View {
        if let note = transaction.note {
            Text(verbatim: note)
                .lineLimit(1)
            dateLine(language: language)
        } else {
            dateLine(language: language, isHeadline: true)
        }
    }

    private func dateLine(language: AppLanguage, isHeadline: Bool = false) -> some View {
        TransactionDateLine(
            transaction: transaction,
            dateFormat: dateFormat,
            walletName: Self.dateLineWalletName(for: transaction, wallets: wallets, language: language),
            isHeadline: isHeadline
        )
    }

    @ViewBuilder
    private func title(language: AppLanguage) -> some View {
        if transaction.amount == nil {
            NeedsCheckLabel()
        } else {
            switch transaction.kind {
            case .transfer:
                Text(verbatim: Self.transferTitle(for: transaction, wallets: wallets, language: language))
            case .adjustment:
                Text("transactions.adjustment")
            case .expense, .income, nil:
                Text(CategoryDisplayName.name(for: category, language: language))
            }
        }
    }

    @ViewBuilder
    private func amountText(language: AppLanguage) -> some View {
        if let amount = transaction.amount {
            Text(verbatim: Self.amountString(amount, kind: transaction.kind, language: language))
        } else {
            Text(verbatim: "—")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Shared rules

    /// The chip symbol of a transfer or an adjustment; nil for kinds drawn with their category icon.
    static func kindSymbolName(for kind: TransactionKind?) -> String? {
        switch kind {
        case .transfer: transferSymbol
        case .adjustment: adjustmentSymbol
        case .expense, .income, nil: nil
        }
    }

    /// "BCA → GoPay", naming a missing wallet "No wallet".
    static func transferTitle(for transaction: Domain.Transaction, wallets: [UUID: Wallet], language: AppLanguage) -> String {
        let source = WalletDisplayName.name(for: transaction.walletID.flatMap { wallets[$0] }, language: language)
        let destination = WalletDisplayName.name(for: transaction.destinationWalletID.flatMap { wallets[$0] }, language: language)
        return source + transferArrow + destination
    }

    /// The wallet shown after the time; nil for a transfer, whose title already names both wallets, or an unknown wallet.
    static func dateLineWalletName(for transaction: Domain.Transaction, wallets: [UUID: Wallet], language: AppLanguage) -> String? {
        guard transaction.kind != .transfer, let wallet = transaction.walletID.flatMap({ wallets[$0] }) else {
            return nil
        }
        return WalletDisplayName.name(for: wallet, language: language)
    }

    /// Income gets "+"; an adjustment is signed ("+Rp5,000" / "−Rp5,000"); everything else is plain.
    static func amountString(_ amount: Decimal, kind: TransactionKind?, language: AppLanguage) -> String {
        switch kind {
        case .income:
            return plusSign + MoneyFormatter.string(amount, language: language)
        case .adjustment:
            let sign = amount < 0 ? minusSign : plusSign
            return sign + MoneyFormatter.string(abs(amount), language: language)
        case .expense, .transfer, nil:
            return MoneyFormatter.string(amount, language: language)
        }
    }
}

// MARK: - Kind icon

/// The chip of a transfer or an adjustment: its symbol on a neutral square, since neither has a category color.
struct KindIcon: View {
    // MARK: - Constants

    private static let cornerRatio: CGFloat = 0.32
    private static let glyphRatio: CGFloat = 0.5
    private static let baseSize: CGFloat = 28

    // MARK: - Properties

    let symbolName: String
    @ScaledMetric private var scale: CGFloat = 1

    // MARK: - Body

    var body: some View {
        let side = Self.baseSize * scale
        Image(systemName: symbolName)
            .font(.system(size: side * Self.glyphRatio, weight: .semibold))
            .foregroundStyle(Color(.ink))
            .frame(width: side, height: side)
            .background(Color(.hairline), in: .rect(cornerRadius: side * Self.cornerRatio, style: .continuous))
    }
}

// MARK: - Date line

/// An `Attention` warning triangle for a pending (unconfirmed) transaction, then its date and wallet, in footnote gray.
/// A row without an amount already shows the "Needs a check" triangle, so it gets no second one;
/// a row with an amount that doesn't count yet shows "Not counted yet" in place of the triangle.
private struct TransactionDateLine: View {
    // MARK: - Constants

    /// The same triangle as "Needs a check", so every row that wants the owner's attention looks alike (owner's pick).
    private static let pendingSymbol = NeedsCheckLabel.symbolName

    // MARK: - Properties

    let transaction: Domain.Transaction
    let dateFormat: Date.FormatStyle
    /// The wallet's display name after the date; nil shows none.
    let walletName: String?
    /// Body text in the primary color, for a row whose first line is its date.
    var isHeadline = false

    // MARK: - Body

    var body: some View {
        HStack(spacing: 4) {
            if transaction.amount != nil && !transaction.isCounted {
                NeedsCheckLabel("transactions.notCounted")
            } else if transaction.status == .pending && transaction.amount != nil {
                Image(systemName: Self.pendingSymbol)
                    .foregroundStyle(Color(.attention))
                    .accessibilityLabel(Text("transactions.pending"))
            }
            Text(transaction.date, format: dateFormat)
                .foregroundStyle(textStyle)
            if let walletName {
                Text(verbatim: TransactionRow.walletSeparator + walletName)
                    .foregroundStyle(textStyle)
                    .lineLimit(1)
            }
        }
        .font(isHeadline ? .body : .footnote)
    }

    // MARK: - Helpers

    private var textStyle: HierarchicalShapeStyle {
        isHeadline ? .primary : .secondary
    }
}

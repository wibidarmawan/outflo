//
//  TransactionRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// One transaction: icon chip, category over one "note · time · wallet" line, and the amount.
struct TransactionRow: View {
    // MARK: - Constants

    /// Day and time, for lists that span days.
    static let dayAndTime = Date.FormatStyle.dateTime.day().month(.abbreviated).hour().minute()
    /// Time only, for lists already grouped by day.
    static let timeOnly = Date.FormatStyle.dateTime.hour().minute()
    /// Between the note, the date and the wallet ("10:30 · BCA").
    /// Starts with a no-break space, so a wrapped line never begins with the dot.
    fileprivate static let detailSeparator = "\u{00A0}· "
    private static let iconSize: CGFloat = 40
    /// Lets a very long amount shrink instead of losing its last digits.
    private static let amountMinimumScale: CGFloat = 0.6
    private static let transferSymbol = "arrow.left.arrow.right"
    private static let adjustmentSymbol = "slider.horizontal.3"
    private static let beforeOpeningBalanceSymbol = "info.circle"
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
    private let isBeforeOpeningBalance: Bool
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the amount moves under the text instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates a row.
    /// - Parameters:
    ///   - wallets: every wallet by id, for the wallet name and a transfer's title; empty hides them.
    ///   - dateFormat: `dayAndTime` by default; `timeOnly` under a day header.
    ///   - headline: `.category` by default; `.note` when the screen title already names the category.
    ///   - isBeforeOpeningBalance: true in a wallet's history when the wallet's balance leaves this transaction out.
    init(
        transaction: Domain.Transaction,
        category: Domain.Category?,
        wallets: [UUID: Wallet] = [:],
        dateFormat: Date.FormatStyle = TransactionRow.dayAndTime,
        headline: Headline = .category,
        isBeforeOpeningBalance: Bool = false
    ) {
        self.transaction = transaction
        self.category = category
        self.wallets = wallets
        self.dateFormat = dateFormat
        self.headline = headline
        self.isBeforeOpeningBalance = isBeforeOpeningBalance
    }

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        layout {
            leadingIcon
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                if headline == .note && transaction.amount != nil {
                    noteHeadlineLines(language: language)
                } else {
                    categoryHeadlineLines(language: language)
                }
                // One that isn't counted at all already says so.
                if isBeforeOpeningBalance && transaction.isCounted {
                    beforeOpeningBalanceLine
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            amountText(language: language)
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Self.amountMinimumScale)
                // Shrinks to fit the width only, never the height.
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Subviews

    @ViewBuilder
    private var leadingIcon: some View {
        if let symbolName = Self.kindSymbolName(for: transaction.kind) {
            KindIcon(symbolName: symbolName, size: Self.iconSize)
        } else {
            CategoryIcon(category: category, size: Self.iconSize)
        }
    }

    @ViewBuilder
    private func categoryHeadlineLines(language: AppLanguage) -> some View {
        title(language: language)
            .font(.body.weight(.semibold))
            .foregroundStyle(Color(.ink))
            // Long names wrap instead of being cut.
            .fixedSize(horizontal: false, vertical: true)
        detailLine(note: transaction.note, language: language)
    }

    @ViewBuilder
    private func noteHeadlineLines(language: AppLanguage) -> some View {
        if let note = transaction.note {
            Text(verbatim: note)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(.ink))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            detailLine(language: language)
        } else {
            detailLine(language: language, isHeadline: true)
        }
    }

    /// Not `Attention`: the balance is right and nothing has to be checked.
    private var beforeOpeningBalanceLine: some View {
        Label("wallet.beforeOpening", systemImage: Self.beforeOpeningBalanceSymbol)
            .labelStyle(CompactLabelStyle())
            .font(.subheadline)
            .foregroundStyle(Color(.inkSecondary))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func detailLine(note: String? = nil, language: AppLanguage, isHeadline: Bool = false) -> some View {
        TransactionDetailLine(
            transaction: transaction,
            note: note,
            dateFormat: dateFormat,
            walletName: Self.dateLineWalletName(for: transaction, wallets: wallets, language: language),
            isHeadline: isHeadline
        )
    }

    @ViewBuilder
    private func title(language: AppLanguage) -> some View {
        if transaction.amount == nil {
            NeedsCheckLabel()
                .labelStyle(CompactLabelStyle())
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
            Text(Self.signedAmount(amount, kind: transaction.kind, language: language))
                .foregroundStyle(Color(.ink))
        } else {
            Text(verbatim: "—")
                .foregroundStyle(Color(.inkSecondary))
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

    /// "22 Dec 10:30 · BCA", or the date alone when there is no wallet to name.
    static func dateAndWallet(_ date: Date, format: Date.FormatStyle, walletName: String?, locale: Locale) -> String {
        [date.formatted(format.locale(locale)), walletName].compactMap(\.self).joined(separator: detailSeparator)
    }

    /// The amount with "Rp" and a colored sign: "−Rp35,000" for an expense, "+Rp35,000" for income.
    /// An adjustment is signed by its direction; a transfer or an unknown kind has no sign.
    static func signedAmount(_ amount: Decimal, kind: TransactionKind?, language: AppLanguage) -> AttributedString {
        let signText = sign(of: amount, kind: kind)
        var coloredSign = AttributedString(signText)
        coloredSign.foregroundColor = signText == plusSign ? Color(.incomeText) : Color(.expenseText)
        return coloredSign + AttributedString(MoneyFormatter.string(magnitude(of: amount, kind: kind), language: language))
    }

    private static func sign(of amount: Decimal, kind: TransactionKind?) -> String {
        switch kind {
        case .income: plusSign
        case .adjustment: amount < 0 ? minusSign : plusSign
        case .expense: minusSign
        case .transfer, nil: ""
        }
    }

    /// Only an adjustment carries its sign separately.
    private static func magnitude(of amount: Decimal, kind: TransactionKind?) -> Decimal {
        kind == .adjustment ? abs(amount) : amount
    }
}

// MARK: - Kind icon

/// The chip of a transfer or an adjustment: its symbol on a neutral square, since neither has a category color.
struct KindIcon: View {
    // MARK: - Constants

    private static let cornerRatio: CGFloat = 0.32
    private static let glyphRatio: CGFloat = 0.5

    // MARK: - Properties

    let symbolName: String
    /// The side length at the default text size; it scales with Dynamic Type.
    var size: CGFloat = 28
    @ScaledMetric private var scale: CGFloat = 1

    // MARK: - Body

    var body: some View {
        let side = size * scale
        Image(systemName: symbolName)
            .font(.system(size: side * Self.glyphRatio, weight: .semibold))
            .foregroundStyle(Color(.ink))
            .frame(width: side, height: side)
            .background(Color(.hairline), in: .rect(cornerRadius: side * Self.cornerRatio, style: .continuous))
    }
}

// MARK: - Detail line

/// "Note · time · wallet" on one line, where only the note gets cut.
/// The note has its own line at accessibility sizes, or when the rest would leave it almost no room.
/// An `Attention` warning triangle comes first for a pending (unconfirmed) transaction.
/// A row without an amount already shows the "Needs a check" triangle, so it gets no second one;
/// a row with an amount that doesn't count yet shows "Not counted yet" in place of the triangle.
private struct TransactionDetailLine: View {
    // MARK: - Constants

    /// The same triangle as "Needs a check", so every row that wants the owner's attention looks alike (owner's pick).
    private static let pendingSymbol = NeedsCheckLabel.symbolName
    private static let markSpacing: CGFloat = 4

    // MARK: - Properties

    let transaction: Domain.Transaction
    /// The note before the time; nil when there is none or the row's first line already shows it.
    let note: String?
    let dateFormat: Date.FormatStyle
    /// The wallet's display name after the date; nil shows none.
    let walletName: String?
    /// Name-sized text in the primary color, for a row whose first line is its date.
    let isHeadline: Bool
    /// The least room worth sharing a line with a note.
    @ScaledMetric(relativeTo: .subheadline) private var minimumNoteWidth: CGFloat = 44
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        content
            .font(isHeadline ? .body.weight(.semibold) : .subheadline)
            .foregroundStyle(isHeadline ? Color(.ink) : Color(.inkSecondary))
    }

    // MARK: - Subviews

    @ViewBuilder
    private var content: some View {
        if transaction.amount != nil && !transaction.isCounted {
            if dynamicTypeSize.isAccessibilitySize {
                stackedNotCounted
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Self.markSpacing) {
                        notCountedLabel
                        details
                    }
                    stackedNotCounted
                }
            }
        } else if transaction.status == .pending && transaction.amount != nil {
            HStack(alignment: .firstTextBaseline, spacing: Self.markSpacing) {
                Image(systemName: Self.pendingSymbol)
                    .foregroundStyle(Color(.attention))
                    .accessibilityLabel(Text("transactions.pending"))
                details
            }
        } else {
            details
        }
    }

    private var stackedNotCounted: some View {
        VStack(alignment: .leading, spacing: 0) {
            notCountedLabel
            details
        }
    }

    private var notCountedLabel: some View {
        NeedsCheckLabel("transactions.notCounted")
            .labelStyle(CompactLabelStyle())
            .foregroundStyle(Color(.attention))
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var details: some View {
        if let note {
            if dynamicTypeSize.isAccessibilitySize {
                stackedDetails(note: note)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) {
                        Text(verbatim: note)
                            .frame(idealWidth: minimumNoteWidth)
                        Text(verbatim: TransactionRow.detailSeparator + dateAndWallet)
                            .layoutPriority(1)
                    }
                    .lineLimit(1)
                    stackedDetails(note: note)
                }
            }
        } else {
            dateAndWalletText
        }
    }

    private func stackedDetails(note: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: note)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            dateAndWalletText
        }
    }

    /// Wraps instead of being cut.
    private var dateAndWalletText: some View {
        Text(verbatim: dateAndWallet)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Helpers

    private var dateAndWallet: String {
        TransactionRow.dateAndWallet(transaction.date, format: dateFormat, walletName: walletName, locale: locale)
    }
}

//
//  TransactionRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// One transaction: icon chip, the category over its note and time, and the amount over its wallet at the trailing edge.
struct TransactionRow: View {
    // MARK: - Constants

    /// Day and time, for lists that span days.
    static let dayAndTime = Date.FormatStyle.dateTime.day().month(.abbreviated).hour().minute()
    /// Time only, for lists already grouped by day.
    static let timeOnly = Date.FormatStyle.dateTime.hour().minute()
    /// Between the date and the wallet ("10:30 · BCA").
    /// Starts with a no-break space, so a wrapped line never begins with the dot.
    private static let detailSeparator = "\u{00A0}· "
    private static let iconSize: CGFloat = 32
    private static let iconSpacing: CGFloat = 12
    /// Between the texts and the amount or wallet beside them.
    private static let columnSpacing: CGFloat = 12
    private static let stackedSpacing: CGFloat = 6
    /// Lets a very long amount shrink instead of losing its last digits.
    private static let amountMinimumScale: CGFloat = 0.6
    private static let transferSymbol = "arrow.left.arrow.right"
    private static let adjustmentSymbol = "slider.horizontal.3"
    private static let beforeOpeningBalanceSymbol = "info.circle"
    private static let transferArrow = " → "
    private static let deletedMoneyOwedKey = "moneyOwed.deleted"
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
    private let moneyOwedNames: [UUID: String]
    private let dateFormat: Date.FormatStyle
    private let headline: Headline
    private let isBeforeOpeningBalance: Bool
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the amount moves under the text instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates a row.
    /// - Parameters:
    ///   - wallets: every wallet by id, for the wallet name and a transfer's title; empty hides them.
    ///   - moneyOwedNames: who owes by item id, for the title of a loan or repayment.
    ///   - dateFormat: `dayAndTime` by default; `timeOnly` under a day header.
    ///   - headline: `.category` by default; `.note` when the screen title already names the category.
    ///   - isBeforeOpeningBalance: true in a wallet's history when the wallet's balance leaves this transaction out.
    init(
        transaction: Domain.Transaction,
        category: Domain.Category?,
        wallets: [UUID: Wallet] = [:],
        moneyOwedNames: [UUID: String] = [:],
        dateFormat: Date.FormatStyle = TransactionRow.dayAndTime,
        headline: Headline = .category,
        isBeforeOpeningBalance: Bool = false
    ) {
        self.transaction = transaction
        self.category = category
        self.wallets = wallets
        self.moneyOwedNames = moneyOwedNames
        self.dateFormat = dateFormat
        self.headline = headline
        self.isBeforeOpeningBalance = isBeforeOpeningBalance
    }

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                stackedContent(language: language)
            } else {
                columnContent(language: language)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Subviews

    /// The amount shares only the first line and the wallet only the lines below, so a long one never narrows the other's line.
    private func columnContent(language: AppLanguage) -> some View {
        HStack(alignment: .top, spacing: Self.iconSpacing) {
            leadingIcon
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: Self.columnSpacing) {
                    headlineLine(language: language)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    amountText(language: language)
                        .layoutPriority(1)
                }
                HStack(alignment: .top, spacing: Self.columnSpacing) {
                    detailLines
                        .frame(maxWidth: .infinity, alignment: .leading)
                    walletText(language: language)
                        .multilineTextAlignment(.trailing)
                }
                beforeOpeningBalanceLine
            }
        }
    }

    private func stackedContent(language: AppLanguage) -> some View {
        VStack(alignment: .leading, spacing: Self.stackedSpacing) {
            leadingIcon
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                headlineLine(language: language)
                detailLines
                beforeOpeningBalanceLine
            }
            VStack(alignment: .leading, spacing: 0) {
                amountText(language: language)
                walletText(language: language)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var leadingIcon: some View {
        if let symbolName = Self.kindSymbolName(for: transaction.kind) {
            KindIcon(symbolName: symbolName, size: Self.iconSize)
        } else {
            CategoryIcon(category: category, size: Self.iconSize)
        }
    }

    /// The first line: the category, or the note (the time when there is none) in a list of one category.
    @ViewBuilder
    private func headlineLine(language: AppLanguage) -> some View {
        if !leadsWithNote {
            title(language: language)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(.ink))
                // Long names wrap instead of being cut.
                .fixedSize(horizontal: false, vertical: true)
        } else if let note = transaction.note {
            noteText(note)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(.ink))
        } else {
            TransactionTimeLine(transaction: transaction, dateFormat: dateFormat, isHeadline: true)
        }
    }

    /// The note and the time, each on its own line, without what the first line already shows.
    private var detailLines: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let note = transaction.note, !leadsWithNote {
                noteText(note)
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
            }
            if transaction.note != nil || !leadsWithNote {
                TransactionTimeLine(transaction: transaction, dateFormat: dateFormat, isHeadline: false)
            }
        }
    }

    /// One line, except at accessibility text sizes, where nothing is cut.
    private func noteText(_ note: String) -> some View {
        Text(verbatim: note)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
    }

    /// Wraps instead of being cut.
    @ViewBuilder
    private func walletText(language: AppLanguage) -> some View {
        if let name = Self.dateLineWalletName(for: transaction, wallets: wallets, language: language) {
            Text(verbatim: name)
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Not `Attention`: the balance is right and nothing has to be checked.
    @ViewBuilder
    private var beforeOpeningBalanceLine: some View {
        // One that isn't counted at all already says so.
        if isBeforeOpeningBalance && transaction.isCounted {
            Label("wallet.beforeOpening", systemImage: Self.beforeOpeningBalanceSymbol)
                .labelStyle(CompactLabelStyle())
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func title(language: AppLanguage) -> some View {
        if transaction.amount == nil {
            NeedsCheckLabel()
                .labelStyle(CompactLabelStyle())
        } else {
            switch transaction.kind {
            case .transfer:
                Text(verbatim: Self.transferTitle(
                    for: transaction, wallets: wallets, moneyOwedNames: moneyOwedNames, language: language
                ))
            case .adjustment:
                Text("transactions.adjustment")
            case .expense, .income, nil:
                Text(CategoryDisplayName.name(for: category, language: language))
            }
        }
    }

    private func amountText(language: AppLanguage) -> some View {
        Group {
            if let amount = transaction.amount {
                Text(Self.signedAmount(amount, kind: transaction.kind, language: language))
                    .foregroundStyle(Color(.ink))
            } else {
                Text(verbatim: "—")
                    .foregroundStyle(Color(.inkSecondary))
                    .accessibilityHidden(true)
            }
        }
        .font(.body.weight(.semibold))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(Self.amountMinimumScale)
        // Shrinks to fit the width only, never the height.
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Helpers

    /// A row without an amount leads with "Needs a check" instead.
    private var leadsWithNote: Bool {
        headline == .note && transaction.amount != nil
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

    /// "BCA → GoPay", naming a missing wallet "No wallet"; a loan or repayment names the person on the other side.
    static func transferTitle(
        for transaction: Domain.Transaction,
        wallets: [UUID: Wallet],
        moneyOwedNames: [UUID: String],
        language: AppLanguage
    ) -> String {
        func name(of walletID: UUID?) -> String {
            guard walletID == nil, let moneyOwedID = transaction.moneyOwedID else {
                return WalletDisplayName.name(for: walletID.flatMap { wallets[$0] }, language: language)
            }
            return moneyOwedNames[moneyOwedID] ?? Localizer.string(deletedMoneyOwedKey, language: language)
        }
        return name(of: transaction.walletID) + transferArrow + name(of: transaction.destinationWalletID)
    }

    /// The wallet shown under the amount, or after the date on a Review card; nil for a transfer, whose title already names both wallets, or an unknown wallet.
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

/// The chip of a transfer, an adjustment, a debt or money owed: its symbol on a neutral square, since none has a category color.
struct KindIcon: View {
    // MARK: - Constants

    private static let cornerRatio: CGFloat = 0.32
    private static let glyphRatio: CGFloat = 0.5

    // MARK: - Properties

    let symbolName: String
    /// The side length at the default text size; it scales with Dynamic Type.
    var size: CGFloat = 28
    /// The symbol's color; quieter on an empty row.
    var tint = Color(.ink)
    @ScaledMetric private var scale: CGFloat = 1

    // MARK: - Body

    var body: some View {
        let side = size * scale
        Image(systemName: symbolName)
            .font(.system(size: side * Self.glyphRatio, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: side, height: side)
            .background(Color(.hairline), in: .rect(cornerRadius: side * Self.cornerRatio, style: .continuous))
    }
}

// MARK: - Time line

/// When the transaction happened.
/// An `Attention` warning triangle comes first for a pending (unconfirmed) transaction.
/// A row without an amount already shows the "Needs a check" triangle, so it gets no second one;
/// a row with an amount that doesn't count yet shows "Not counted yet" in place of the triangle.
private struct TransactionTimeLine: View {
    // MARK: - Constants

    /// The same triangle as "Needs a check", so every row that wants the owner's attention looks alike (owner's pick).
    private static let pendingSymbol = NeedsCheckLabel.symbolName
    private static let markSpacing: CGFloat = 4

    // MARK: - Properties

    let transaction: Domain.Transaction
    let dateFormat: Date.FormatStyle
    /// Name-sized text in the primary color, for a row whose first line is its date.
    let isHeadline: Bool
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
                        timeText
                    }
                    stackedNotCounted
                }
            }
        } else if transaction.status == .pending && transaction.amount != nil {
            HStack(alignment: .firstTextBaseline, spacing: Self.markSpacing) {
                Image(systemName: Self.pendingSymbol)
                    .foregroundStyle(Color(.attention))
                    .accessibilityLabel(Text("transactions.pending"))
                timeText
            }
        } else {
            timeText
        }
    }

    private var stackedNotCounted: some View {
        VStack(alignment: .leading, spacing: 0) {
            notCountedLabel
            timeText
        }
    }

    private var notCountedLabel: some View {
        NeedsCheckLabel("transactions.notCounted")
            .labelStyle(CompactLabelStyle())
            .foregroundStyle(Color(.attention))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Wraps instead of being cut.
    private var timeText: some View {
        Text(verbatim: transaction.date.formatted(dateFormat.locale(locale)))
            .fixedSize(horizontal: false, vertical: true)
    }
}

//
//  ReceiptMatchCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// Offers to merge a scanned receipt with the notification that already recorded the same amount.
struct ReceiptMatchCard: View {
    // MARK: - Constants

    private static let notificationSymbol = "bell.fill"
    private static let iconSize: CGFloat = 40

    // MARK: - Properties

    /// The notification's transaction.
    let match: Domain.Transaction
    /// The wallet the notification belongs to, if any.
    let wallet: Wallet?
    /// True when merging turns the notification's expense into a transfer.
    let isTransfer: Bool
    /// False while the form still needs wallets for the merge.
    let canMerge: Bool
    /// True when the chosen To wallet is the one the money leaves.
    let mergesIntoSameWallet: Bool
    /// Called when the owner taps Merge.
    let onMerge: () -> Void
    /// Called when the owner taps Keep Separate.
    let onKeepSeparate: () -> Void
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the chip moves above the text.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the card.
    init(
        match: Domain.Transaction,
        wallet: Wallet?,
        isTransfer: Bool,
        canMerge: Bool,
        mergesIntoSameWallet: Bool,
        onMerge: @escaping () -> Void,
        onKeepSeparate: @escaping () -> Void
    ) {
        self.match = match
        self.wallet = wallet
        self.isTransfer = isTransfer
        self.canMerge = canMerge
        self.mergesIntoSameWallet = mergesIntoSameWallet
        self.onMerge = onMerge
        self.onKeepSeparate = onKeepSeparate
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            actionButtons
        }
        .padding(.vertical, 4)
    }

    // MARK: - Subviews

    private var header: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            KindIcon(symbolName: Self.notificationSymbol, size: Self.iconSize)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                title
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color(.ink))
                    .monospacedDigit()
                Group {
                    Text(bodyKey)
                    if !canMerge {
                        Text(mergesIntoSameWallet ? "form.receiptMatch.sameWallet" : "form.receiptMatch.chooseWallets")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var title: Text {
        let amount = MoneyFormatter.string(match.amount ?? 0, language: language)
        let time = match.date.formatted(TransactionRow.timeOnly.locale(locale))
        guard let wallet else {
            return Text("form.receiptMatch.titleNoWallet \(amount) \(time)")
        }
        return Text("form.receiptMatch.title \(amount) \(WalletDisplayName.name(for: wallet, language: language)) \(time)")
    }

    private var bodyKey: LocalizedStringKey {
        isTransfer ? "form.receiptMatch.transferBody" : "form.receiptMatch.body"
    }

    private var actionButtons: some View {
        CardActionButtons(
            secondaryKey: "form.receiptMatch.separate",
            primaryKey: "form.receiptMatch.merge",
            isPrimaryEnabled: canMerge,
            onSecondary: onKeepSeparate,
            onPrimary: onMerge
        )
    }

    // MARK: - Helpers

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }
}

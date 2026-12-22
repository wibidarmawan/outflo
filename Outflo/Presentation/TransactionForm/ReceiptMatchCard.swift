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
    /// At accessibility text sizes the action buttons stack vertically so labels never truncate.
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
        HStack(alignment: .top, spacing: 12) {
            KindIcon(symbolName: Self.notificationSymbol)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                title
                    .font(.headline)
                    .monospacedDigit()
                Group {
                    Text(bodyKey)
                    if !canMerge {
                        Text(mergesIntoSameWallet ? "form.receiptMatch.sameWallet" : "form.receiptMatch.chooseWallets")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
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
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Button(action: onMerge) {
                Text("form.receiptMatch.merge")
                    .frame(maxWidth: .infinity)
                    // The fill is the label-color tint, so the title takes the background color to stay readable.
                    .foregroundStyle(.background)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canMerge)

            Button(action: onKeepSeparate) {
                Text("form.receiptMatch.separate")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - Helpers

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }
}

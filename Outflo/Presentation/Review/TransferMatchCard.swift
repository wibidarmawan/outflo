//
//  TransferMatchCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Domain
import SwiftUI

/// A suggested transfer pairing an outgoing expense and an incoming income notification across two wallets.
struct TransferMatchCard: View {
    // MARK: - Constants

    private static let transferSymbol = "arrow.left.arrow.right"

    // MARK: - Properties

    /// The candidate transfer match to display.
    let match: TransferMatch
    /// Every wallet by id, used to resolve the source and destination wallet names.
    let wallets: [UUID: Wallet]
    /// Called when the owner taps Merge.
    let onMerge: () -> Void
    /// Called when the owner taps Not a Transfer.
    let onDismiss: () -> Void
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the action buttons stack vertically so labels never truncate.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates a transfer match card.
    /// - Parameters:
    ///   - match: The paired outgoing and incoming notifications.
    ///   - wallets: Every wallet by id, for displaying the source and destination names.
    ///   - onMerge: Runs when the owner confirms the transfer merge.
    ///   - onDismiss: Runs when the owner dismisses the match.
    init(
        match: TransferMatch,
        wallets: [UUID: Wallet],
        onMerge: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.match = match
        self.wallets = wallets
        self.onMerge = onMerge
        self.onDismiss = onDismiss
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
            KindIcon(symbolName: Self.transferSymbol)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("review.transferMatch.title \(sourceWalletName) \(destinationWalletName)")
                    .font(.headline)
                Text(verbatim: MoneyFormatter.string(match.incoming.amount ?? 0, language: language))
                    .font(.body.weight(.medium))
                    .monospacedDigit()
                if match.fee > 0 {
                    Text("review.transferMatch.fee \(MoneyFormatter.string(match.fee, language: language))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var actionButtons: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Button(action: onMerge) {
                Text("review.transferMatch.merge")
                    .frame(maxWidth: .infinity)
                    // The fill is the label-color tint, so the title takes the background color to stay readable.
                    .foregroundStyle(.background)
            }
            .buttonStyle(.borderedProminent)

            Button(action: onDismiss) {
                Text("review.transferMatch.dismiss")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - Helpers

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }

    private var sourceWalletName: String {
        WalletDisplayName.name(for: match.outgoing.walletID.flatMap { wallets[$0] }, language: language)
    }

    private var destinationWalletName: String {
        WalletDisplayName.name(for: match.incoming.walletID.flatMap { wallets[$0] }, language: language)
    }
}

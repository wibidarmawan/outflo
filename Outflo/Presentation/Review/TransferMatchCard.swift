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
    private static let iconSize: CGFloat = 40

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
    /// At accessibility text sizes the chip moves above the text.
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
    }

    // MARK: - Subviews

    private var header: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            KindIcon(symbolName: Self.transferSymbol, size: Self.iconSize)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("review.transferMatch.title \(sourceWalletName) \(destinationWalletName)")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color(.ink))
                Text(verbatim: MoneyFormatter.plain(match.incoming.amount ?? 0, language: language))
                    .accessibilityLabel(Text(verbatim: MoneyFormatter.string(match.incoming.amount ?? 0, language: language)))
                    .font(.body)
                    .foregroundStyle(Color(.ink))
                    .monospacedDigit()
                if match.fee > 0 {
                    Text("review.transferMatch.fee \(MoneyFormatter.string(match.fee, language: language))")
                        .font(.subheadline)
                        .foregroundStyle(Color(.inkSecondary))
                        .monospacedDigit()
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var actionButtons: some View {
        CardActionButtons(
            secondaryKey: "review.transferMatch.dismiss",
            primaryKey: "review.transferMatch.merge",
            onSecondary: onDismiss,
            onPrimary: onMerge
        )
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

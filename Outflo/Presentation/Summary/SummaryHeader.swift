//
//  SummaryHeader.swift
//  Outflo
//
//  Created by Wibi Darmawan on 23/12/26.
//

import Domain
import SwiftUI

/// Summary's first lines: the month with its net, the eye, and ‹ ›. It is content, not a toolbar, so it scrolls away.
struct SummaryHeader: View {
    // MARK: - Constants

    private static let buttonSize: CGFloat = 44
    private static let spacing: CGFloat = 12
    private static let netSpacing: CGFloat = 2
    private static let eyeSpacing: CGFloat = 4
    /// The controls keep their size at larger text sizes, like toolbar buttons.
    private static let controlsMaximumTypeSize = DynamicTypeSize.large

    // MARK: - Properties

    /// The month as text, such as "December 2026".
    let title: String
    /// Income minus expenses; nil shows no net, for a month that is loading or has nothing.
    let net: Decimal?
    /// Called when the eye is tapped.
    let toggleAmounts: @MainActor () -> Void
    let canGoToNextMonth: Bool
    let previousMonth: @MainActor () async -> Void
    let nextMonth: @MainActor () async -> Void
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Self.spacing) {
                titleAndNet
                    .lineLimit(1)
                Spacer(minLength: 0)
                HStack(spacing: Self.eyeSpacing) {
                    eye
                    stepButtons
                }
            }
            // A large title takes its own line instead of being cut.
            VStack(alignment: .leading, spacing: Self.spacing) {
                titleAndNet
                    .fixedSize(horizontal: false, vertical: true)
                // The eye comes last here, so ‹ › stay in place in a month without one.
                HStack(spacing: Self.eyeSpacing) {
                    stepButtons
                    eye
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Subviews

    private var titleAndNet: some View {
        VStack(alignment: .leading, spacing: Self.netSpacing) {
            titleText
            if let net {
                netText(net)
            }
        }
    }

    private func netText(_ net: Decimal) -> some View {
        let language = AppLanguage(locale: locale)
        let mask = AmountMask(isHidden: hidesAmounts, language: language)
        let line = Text(netLine(mask.shown(MoneyFormatter.plainNet(net, language: language)), language: language))
        // Two views, so hiding fades instead of rolling the digits.
        return ZStack(alignment: .leading) {
            if hidesAmounts {
                line
                    .transition(.opacity)
            } else {
                line
                    .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
                    .transition(.opacity)
            }
        }
        .font(.subheadline)
        .monospacedDigit()
        .foregroundStyle(Color(.inkSecondary))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("summary.net"))
        .accessibilityValue(Text(verbatim: mask.spoken(MoneyFormatter.netString(net, language: language))))
    }

    /// "Net +9,015,800" with the amount in the main text color; one text, so it can wrap at large sizes.
    private func netLine(_ shownNet: String, language: AppLanguage) -> AttributedString {
        var amount = AttributedString(shownNet)
        amount.inlinePresentationIntent = .stronglyEmphasized
        amount.foregroundColor = Color(.ink)
        return AttributedString(Localizer.string("summary.net", language: language) + " ") + amount
    }

    private var titleText: some View {
        Text(verbatim: title)
            .font(.title2.bold())
            .foregroundStyle(Color(.ink))
            .accessibilityAddTraits(.isHeader)
    }

    /// The eye sits beside ‹ › and not beside the net, whose width changes when it is hidden.
    @ViewBuilder
    private var eye: some View {
        if net != nil {
            AmountVisibilityButton(isHidden: hidesAmounts, toggle: toggleAmounts)
        }
    }

    private var stepButtons: some View {
        HStack(spacing: 0) {
            stepButton("summary.previousMonth", systemImage: "chevron.left", action: previousMonth)
            stepButton("summary.nextMonth", systemImage: "chevron.right", action: nextMonth)
                .disabled(!canGoToNextMonth)
        }
        .glassEffect(.regular.interactive(), in: .capsule)
        .dynamicTypeSize(...Self.controlsMaximumTypeSize)
    }

    private func stepButton(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        action: @escaping @MainActor () async -> Void
    ) -> some View {
        Button {
            Task { await action() }
        } label: {
            Label(titleKey, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .font(.body.weight(.medium))
                .frame(width: Self.buttonSize, height: Self.buttonSize)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .tint(Color(.ink))
    }
}

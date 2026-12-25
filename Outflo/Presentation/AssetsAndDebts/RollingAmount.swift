//
//  RollingAmount.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

/// An amount with "Rp" whose digits roll when it changes, and fade into dots when the owner hides amounts.
struct RollingAmount: View {
    // MARK: - Constants

    /// Lets a very long amount shrink instead of losing its last digits.
    private static let minimumScale: CGFloat = 0.6

    // MARK: - Properties

    let amount: Decimal
    /// The side the digits and the dots share while one fades into the other.
    var alignment: Alignment = .trailing
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        let mask = AmountMask(isHidden: hidesAmounts, language: language)
        let text = Text(verbatim: mask.shown(MoneyFormatter.string(amount, language: language)))
        // Two views, so hiding fades instead of rolling the digits into the dots.
        ZStack(alignment: alignment) {
            if hidesAmounts {
                text
                    .transition(.opacity)
            } else {
                text
                    .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
                    .transition(.opacity)
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(Self.minimumScale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: mask.spoken(MoneyFormatter.string(amount, language: language))))
    }
}

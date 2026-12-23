//
//  CategoryTotalRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// One full-width category row in Summary's panel: icon chip, name, share of the month and amount; stacked at accessibility text sizes.
struct CategoryTotalRow: View {
    // MARK: - Constants

    private static let iconSize: CGFloat = 40
    /// Lets a very long amount shrink instead of losing its last digits.
    private static let amountMinimumScale: CGFloat = 0.6

    // MARK: - Properties

    /// The category's total for the month.
    let item: CategoryTotal
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts
    /// At accessibility text sizes the amount moves under the name instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        let mask = AmountMask(isHidden: hidesAmounts, language: language)
        let name = CategoryDisplayName.name(for: item.category, language: language)
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            CategoryIcon(category: item.category, size: Self.iconSize)
                .accessibilityHidden(true)
            // A flexible frame instead of a Spacer: the Spacer's minimum length made long names wrap.
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: item.shareText(language: language))
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: mask.shown(MoneyFormatter.plain(item.total, language: language)))
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Self.amountMinimumScale)
                .contentTransition(.opacity)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
        }
        .foregroundStyle(Color(.ink))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text(verbatim: item.spokenValue(mask: mask)))
    }
}

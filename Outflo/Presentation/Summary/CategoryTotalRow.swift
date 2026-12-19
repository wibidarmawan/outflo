//
//  CategoryTotalRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// One category in the Summary list: icon chip, name, share of the month and amount; stacked at accessibility text sizes.
struct CategoryTotalRow: View {
    // MARK: - Constants

    private static let shareFractionDigits = 1

    // MARK: - Properties

    /// The category's total for the month.
    let item: CategoryTotal
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the amount moves under the name instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            CategoryIcon(category: item.category)
                .accessibilityHidden(true)
            // A flexible frame instead of a Spacer: the Spacer's minimum length made long names wrap.
            VStack(alignment: .leading, spacing: 2) {
                Text(CategoryDisplayName.name(for: item.category, language: language))
                Text(item.share, format: shareFormat(language))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(MoneyFormatter.string(item.total, language: language))
                .fontWeight(.medium)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Helpers

    private func shareFormat(_ language: AppLanguage) -> FloatingPointFormatStyle<Double>.Percent {
        .percent.precision(.fractionLength(Self.shareFractionDigits)).locale(language.formattingLocale)
    }
}

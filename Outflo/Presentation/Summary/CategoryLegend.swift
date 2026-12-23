//
//  CategoryLegend.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// The categories beside the donut: a color dot, the name, then the amount and share; each row opens its category.
struct CategoryLegend: View {
    // MARK: - Constants

    private static let rowHeight: CGFloat = 44
    private static let dotSize: CGFloat = 10
    private static let dotRadius: CGFloat = 3
    private static let dotSpacing: CGFloat = 8
    private static let lineSpacing: CGFloat = 1
    private static let minimumTextScale: CGFloat = 0.7
    private static let shareSeparator = " · "

    // MARK: - Properties

    /// The categories to list, highest first.
    let categories: [CategoryTotal]
    /// Called with the tapped row's category total.
    let onSelect: @MainActor (CategoryTotal) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(categories.enumerated()), id: \.offset) { _, item in
                row(item)
            }
        }
    }

    // MARK: - Subviews

    private func row(_ item: CategoryTotal) -> some View {
        let language = AppLanguage(locale: locale)
        let name = CategoryDisplayName.name(for: item.category, language: language)
        return Button {
            onSelect(item)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Self.dotSpacing) {
                RoundedRectangle(cornerRadius: Self.dotRadius, style: .continuous)
                    .fill(CategoryStyle.color(item.category?.displayColorKey))
                    .frame(width: Self.dotSize, height: Self.dotSize)
                VStack(alignment: .leading, spacing: Self.lineSpacing) {
                    Text(verbatim: name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(.ink))
                    amountAndShare(item, language: language)
                        .font(.footnote)
                        .foregroundStyle(Color(.inkSecondary))
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .contentTransition(.opacity)
                .minimumScaleFactor(Self.minimumTextScale)
            }
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text(verbatim: item.spokenValue(mask: mask)))
    }

    /// "812,400 · 36.4%", or the share under the amount when a long amount leaves it no room.
    private func amountAndShare(_ item: CategoryTotal, language: AppLanguage) -> some View {
        let amount = amountText(item, language: language)
        let share = item.shareText(language: language)
        return ViewThatFits(in: .horizontal) {
            Text(amount + AttributedString(Self.shareSeparator + share))
            VStack(alignment: .leading, spacing: 0) {
                Text(amount)
                Text(verbatim: share)
            }
        }
    }

    // MARK: - Text

    /// Hides the amounts while the owner wants that.
    private var mask: AmountMask {
        AmountMask(isHidden: hidesAmounts, language: AppLanguage(locale: locale))
    }

    /// The amount in the main text color.
    private func amountText(_ item: CategoryTotal, language: AppLanguage) -> AttributedString {
        var amount = AttributedString(mask.shown(MoneyFormatter.plain(item.total, language: language)))
        amount.inlinePresentationIntent = .stronglyEmphasized
        amount.foregroundColor = Color(.ink)
        return amount
    }
}

//
//  AssetSectionHeader.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

/// The first row of one type's section: its name and its total. It knows nothing about debts, so other types can use it.
struct AssetSectionHeader: View {
    // MARK: - Constants

    private static let spacing: CGFloat = 12
    private static let lineSpacing: CGFloat = 2
    /// Extra space above every header but the first; the header's row adds it.
    static let spaceAbove: CGFloat = 20
    /// Keeps a total's room free while there is none. As long as most totals, so the header wraps like it will with one.
    private static let typicalTotal: Decimal = 1_000_000

    // MARK: - Properties

    /// The type's name, such as "Debts".
    let titleKey: LocalizedStringKey
    /// What VoiceOver calls the total, such as "Total debt".
    let totalKey: LocalizedStringKey
    /// Nil for a type without items: only the name shows, and a first total fades in without moving the rows below.
    let total: Decimal?
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        let mask = AmountMask(isHidden: hidesAmounts, language: language)
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
                Text(titleKey)
                    .frame(maxWidth: .infinity, alignment: .leading)
                totalText(alignment: .trailing)
                    .layoutPriority(1)
            }
            VStack(alignment: .leading, spacing: Self.lineSpacing) {
                Text(titleKey)
                totalText(alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.title3.bold())
        .foregroundStyle(Color(.ink))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(total == nil ? titleKey : totalKey))
        .accessibilityValue(Text(verbatim: total.map { mask.spoken(MoneyFormatter.string($0, language: language)) } ?? ""))
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Subviews

    /// Two views, so a total fades in and out instead of rolling from the hidden one's digits.
    private func totalText(alignment: Alignment) -> some View {
        ZStack(alignment: alignment) {
            if let total {
                RollingAmount(amount: total, alignment: alignment)
                    .transition(.opacity)
            } else {
                RollingAmount(amount: Self.typicalTotal, alignment: alignment)
                    .hidden()
            }
        }
    }
}

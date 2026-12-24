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

    // MARK: - Properties

    /// The type's name, such as "Debts".
    let titleKey: LocalizedStringKey
    /// What VoiceOver calls the total, such as "Total debt".
    let totalKey: LocalizedStringKey
    let total: Decimal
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
                RollingAmount(amount: total)
                    .layoutPriority(1)
            }
            VStack(alignment: .leading, spacing: Self.lineSpacing) {
                Text(titleKey)
                RollingAmount(amount: total, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.title3.bold())
        .foregroundStyle(Color(.ink))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(totalKey))
        .accessibilityValue(Text(verbatim: mask.spoken(MoneyFormatter.string(total, language: language))))
        .accessibilityAddTraits(.isHeader)
    }
}

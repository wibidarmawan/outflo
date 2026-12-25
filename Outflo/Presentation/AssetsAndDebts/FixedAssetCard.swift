//
//  FixedAssetCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// One fixed asset: its name with what it is worth, and the day that value is from.
struct FixedAssetCard: View {
    // MARK: - Constants

    static let symbolName = "shippingbox"

    // MARK: - Properties

    let asset: FixedAsset
    let calendar: Calendar
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        AssetCard(symbolName: Self.symbolName, name: asset.name, amount: asset.value) {
            Text("fixedAsset.asOf \(dateText)")
                .contentTransition(.opacity)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Text

    private var dateText: String {
        DueDateText.date(asset.valueDate, calendar: calendar, language: AppLanguage(locale: locale))
    }
}

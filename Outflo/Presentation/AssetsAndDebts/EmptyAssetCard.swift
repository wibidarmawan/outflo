//
//  EmptyAssetCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// Stands in for a type without items and opens its form. It is exactly as high as an item row whose texts take one line
/// each, so the first item takes its place without moving anything below.
struct EmptyAssetCard: View {
    // MARK: - Constants

    /// Any text of one line; only its height counts.
    private static let sampleLine = "0"
    /// Lets a long text shrink instead of making the row higher.
    private static let minimumScale: CGFloat = 0.5
    /// Stacked, the hint also gets the line an item row uses for its amount.
    private static let stackedHintLines = 2

    // MARK: - Properties

    let symbolName: String
    /// Says that there is nothing yet, such as "No debts yet".
    let titleKey: LocalizedStringKey
    /// Says what belongs here.
    let hintKey: LocalizedStringKey
    /// Called when the owner taps the row.
    let action: @MainActor () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        Button(action: action) {
            AssetCard(symbolName: symbolName, name: Self.sampleLine, amount: 0) {
                Text(verbatim: Self.sampleLine)
            }
            .hidden()
            .overlay {
                content(isStacked: dynamicTypeSize.isAccessibilitySize)
            }
        }
        .foregroundStyle(.primary)
        .accessibilityHint(Text("assets.add"))
    }

    // MARK: - Subviews

    private func content(isStacked: Bool) -> some View {
        let layout = AssetCardLayout.layout(isStacked: isStacked, alignment: .center)
        return layout {
            HStack(spacing: AssetCardLayout.spacing) {
                KindIcon(symbolName: symbolName, size: AssetCardLayout.iconSize, tint: Color(.inkSecondary))
                    .accessibilityHidden(true)
                if isStacked {
                    Spacer(minLength: 0)
                    plus
                }
            }
            texts(isStacked: isStacked)
            if !isStacked {
                plus
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isStacked ? .topLeading : .leading)
        .accessibilityElement(children: .combine)
    }

    private func texts(isStacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: AssetCardLayout.lineSpacing) {
            Text(titleKey)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(.ink))
                .lineLimit(1)
                .fixedSize(horizontal: false, vertical: true)
            Text(hintKey)
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
                .lineLimit(isStacked ? Self.stackedHintLines : 1)
                .fixedSize(horizontal: false, vertical: true)
        }
        .minimumScaleFactor(Self.minimumScale)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var plus: some View {
        Image(systemName: "plus")
            .font(.title3.weight(.semibold))
            .foregroundStyle(Color.accentColor)
            .accessibilityHidden(true)
    }
}

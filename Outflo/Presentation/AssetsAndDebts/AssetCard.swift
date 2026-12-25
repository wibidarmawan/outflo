//
//  AssetCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// The measures `AssetCard` and `EmptyAssetCard` share.
enum AssetCardLayout {
    /// The same as in Transactions.
    static let iconSize: CGFloat = 32
    static let spacing: CGFloat = 12
    static let stackedSpacing: CGFloat = 6
    static let lineSpacing: CGFloat = 2

    /// Icon beside text, or above it at accessibility text sizes.
    /// - Parameter alignment: how the icon and the text line up beside each other.
    static func layout(isStacked: Bool, alignment: VerticalAlignment) -> AnyLayout {
        isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: stackedSpacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
    }
}

/// One item of any type: a neutral chip, its name with its amount, and a second line; stacked at accessibility text sizes.
struct AssetCard<Detail: View>: View {
    // MARK: - Properties

    let symbolName: String
    let name: String
    /// Nil shows only the name, for a settled item.
    let amount: Decimal?
    /// The second line.
    @ViewBuilder let detail: () -> Detail
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = AssetCardLayout.layout(isStacked: isStacked, alignment: .top)
        layout {
            KindIcon(symbolName: symbolName, size: AssetCardLayout.iconSize)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AssetCardLayout.lineSpacing) {
                nameAndAmount(isStacked: isStacked)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color(.ink))
                detail()
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Name and amount

    /// The amount keeps its place at the top right: a long name wraps beside it. Only accessibility sizes stack them.
    @ViewBuilder
    private func nameAndAmount(isStacked: Bool) -> some View {
        if let amount {
            if isStacked {
                VStack(alignment: .leading, spacing: AssetCardLayout.lineSpacing) {
                    nameText
                    RollingAmount(amount: amount, alignment: .leading)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: AssetCardLayout.spacing) {
                    nameText
                        .frame(maxWidth: .infinity, alignment: .leading)
                    RollingAmount(amount: amount)
                        .layoutPriority(1)
                }
            }
        } else {
            nameText
        }
    }

    /// Wraps instead of being cut.
    private var nameText: some View {
        Text(verbatim: name)
            .fixedSize(horizontal: false, vertical: true)
    }
}

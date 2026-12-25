//
//  AssetCard.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// The measures `AssetCard` and `EmptyAssetCard` share.
enum AssetCardLayout {
    static let iconSize: CGFloat = 46
    static let spacing: CGFloat = 12
    static let stackedSpacing: CGFloat = 6
    static let lineSpacing: CGFloat = 2

    /// Icon beside text, or above it at accessibility text sizes.
    static func layout(isStacked: Bool) -> AnyLayout {
        isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: stackedSpacing))
            : AnyLayout(HStackLayout(spacing: spacing))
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
        let layout = AssetCardLayout.layout(isStacked: isStacked)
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

    @ViewBuilder
    private func nameAndAmount(isStacked: Bool) -> some View {
        if let amount {
            if isStacked {
                stackedNameAndAmount(amount)
            } else {
                // A long name keeps all its letters: the amount drops under it.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AssetCardLayout.spacing) {
                        nameText
                            .frame(maxWidth: .infinity, alignment: .leading)
                        RollingAmount(amount: amount)
                            .layoutPriority(1)
                    }
                    stackedNameAndAmount(amount)
                }
            }
        } else {
            wrappingName
        }
    }

    private func stackedNameAndAmount(_ amount: Decimal) -> some View {
        VStack(alignment: .leading, spacing: AssetCardLayout.lineSpacing) {
            wrappingName
            RollingAmount(amount: amount, alignment: .leading)
        }
    }

    private var wrappingName: some View {
        nameText
            .fixedSize(horizontal: false, vertical: true)
    }

    private var nameText: some View {
        Text(verbatim: name)
    }
}

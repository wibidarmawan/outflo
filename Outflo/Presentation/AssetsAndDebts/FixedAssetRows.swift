//
//  FixedAssetRows.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// The fixed assets' card: the header and the assets. Plain rows without a `Section`, like `DebtRows`.
/// Nothing is ever settled here: an asset that is sold or broken is deleted.
struct FixedAssetRows: View {
    // MARK: - Properties

    let overview: FixedAssetOverview
    let calendar: Calendar
    /// True while a long list shows every item.
    @Binding var isExpanded: Bool
    /// Called by the empty row.
    let onAdd: @MainActor () -> Void
    let onOpen: @MainActor (FixedAsset) -> Void
    let onDelete: @MainActor (FixedAsset) -> Void

    // MARK: - Body

    var body: some View {
        AssetSectionHeader(
            titleKey: "fixedAssets.title",
            totalKey: "fixedAssets.total",
            total: overview.isEmpty ? nil : overview.total
        )
        .sectionCardRow(.top, spaceAbove: SectionCardLayout.spaceBetween)
        if overview.isEmpty {
            EmptyAssetCard(
                symbolName: FixedAssetCard.symbolName,
                titleKey: "fixedAssets.none",
                hintKey: "fixedAssets.none.hint",
                action: onAdd
            )
            .sectionCardRow(.bottom)
        }
        ForEach(shownAssets) { asset in
            AssetRowButton(onOpen: { onOpen(asset) }, onDelete: { onDelete(asset) }) {
                FixedAssetCard(asset: asset, calendar: calendar)
            }
            .sectionCardRow(
                SectionCardPosition(isLast: cardEnd == .items && asset.id == shownAssets.last?.id),
                line: asset.id == shownAssets.first?.id ? .none : .name
            )
        }
        if collapsedCount != nil {
            ShowAllRow(count: overview.assets.count, isExpanded: $isExpanded)
                .sectionCardRow(SectionCardPosition(isLast: cardEnd == .showAll), line: .content)
                .id(AssetKind.fixedAssets)
        }
    }

    // MARK: - Card

    /// The row that rounds the card's bottom. A fixed asset is never paid off.
    private var cardEnd: SectionCardEnd {
        SectionCardEnd(canFold: collapsedCount != nil, settledCount: 0, showsSettled: false)
    }

    // MARK: - Compact list

    /// How many items a folded list shows; nil when the list is too short to fold. An asset is never overdue.
    private var collapsedCount: Int? {
        CompactList.collapsedCount(total: overview.assets.count, overdue: 0)
    }

    private var shownAssets: [FixedAsset] {
        guard let collapsedCount, !isExpanded else {
            return overview.assets
        }
        return Array(overview.assets.prefix(collapsedCount))
    }
}

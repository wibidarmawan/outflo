//
//  MoneyOwedRows.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// The card of money owed to the owner: the header, the items and the settled ones folded away. Plain rows without a
/// `Section`, like `DebtRows`.
struct MoneyOwedRows: View {
    // MARK: - Properties

    let overview: MoneyOwedOverview
    /// Decides what is overdue and how many days are left.
    let today: Date
    let calendar: Calendar
    /// True while a long list shows every item.
    @Binding var isExpanded: Bool
    @Binding var showsSettled: Bool
    /// Called by the empty row.
    let onAdd: @MainActor () -> Void
    let onOpen: @MainActor (MoneyOwed) -> Void
    /// Called by the Mark as Received swipe.
    let onReceive: @MainActor (MoneyOwed) -> Void
    let onDelete: @MainActor (MoneyOwed) -> Void

    // MARK: - Body

    var body: some View {
        AssetSectionHeader(titleKey: "owed.title", totalKey: "owed.total", total: overview.isEmpty ? nil : overview.total)
            .sectionCardRow(.top, spaceAbove: SectionCardLayout.spaceBetween)
        if overview.isEmpty {
            EmptyAssetCard(symbolName: MoneyOwedCard.symbolName, titleKey: "owed.none", hintKey: "owed.none.hint", action: onAdd)
                .sectionCardRow(.bottom)
        } else if overview.active.isEmpty {
            Text("owed.allPaid")
                .foregroundStyle(Color(.inkSecondary))
                .sectionCardRow(.middle)
        }
        ForEach(shownItems) { moneyOwed in
            row(moneyOwed)
                .swipeActions(edge: .leading) {
                    Button("owed.markReceived", systemImage: "checkmark") {
                        onReceive(moneyOwed)
                    }
                    // The app's blue, not green: green means money in.
                    .tint(.accentColor)
                }
                .sectionCardRow(
                    SectionCardPosition(isLast: cardEnd == .items && moneyOwed.id == shownItems.last?.id),
                    line: moneyOwed.id == shownItems.first?.id ? .none : .name
                )
        }
        if collapsedCount != nil {
            ShowAllRow(count: overview.active.count, isExpanded: $isExpanded)
                .sectionCardRow(SectionCardPosition(isLast: cardEnd == .showAll), line: .content)
                .id(AssetKind.moneyOwed)
        }
        if !overview.settled.isEmpty {
            SettledGroup(count: overview.settled.count, isLast: cardEnd == .settledLabel, isExpanded: $showsSettled) {
                ForEach(overview.settled) { moneyOwed in
                    row(moneyOwed)
                        .sectionCardRow(
                            SectionCardPosition(isLast: cardEnd == .settledItems && moneyOwed.id == overview.settled.last?.id),
                            line: .name
                        )
                }
            }
        }
    }

    // MARK: - Subviews

    /// A row that opens the form and swipes to delete.
    private func row(_ moneyOwed: MoneyOwed) -> some View {
        AssetRowButton(onOpen: { onOpen(moneyOwed) }, onDelete: { onDelete(moneyOwed) }) {
            MoneyOwedCard(moneyOwed: moneyOwed, today: today, calendar: calendar)
        }
    }

    // MARK: - Card

    /// The row that rounds the card's bottom.
    private var cardEnd: SectionCardEnd {
        SectionCardEnd(canFold: collapsedCount != nil, settledCount: overview.settled.count, showsSettled: showsSettled)
    }

    // MARK: - Compact list

    /// How many items a folded list shows; nil when the list is too short to fold.
    private var collapsedCount: Int? {
        CompactList.collapsedCount(
            total: overview.active.count,
            overdue: overview.active.count { $0.isOverdue(at: today, calendar: calendar) }
        )
    }

    private var shownItems: [MoneyOwed] {
        guard let collapsedCount, !isExpanded else {
            return overview.active
        }
        return Array(overview.active.prefix(collapsedCount))
    }
}

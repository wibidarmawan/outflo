//
//  MoneyOwedRows.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// The rows of money owed to the owner: the header, the cards and the settled ones folded away. Plain rows without a
/// `Section`, like `DebtRows`.
struct MoneyOwedRows: View {
    // MARK: - Properties

    let overview: MoneyOwedOverview
    /// Decides what is overdue and how many days are left.
    let today: Date
    let calendar: Calendar
    /// True while a long list shows every card.
    @Binding var isExpanded: Bool
    @Binding var showsSettled: Bool
    /// Called by the empty card.
    let onAdd: @MainActor () -> Void
    let onOpen: @MainActor (MoneyOwed) -> Void
    /// Called by the Mark as Received swipe.
    let onReceive: @MainActor (MoneyOwed) -> Void
    let onDelete: @MainActor (MoneyOwed) -> Void

    // MARK: - Body

    var body: some View {
        AssetSectionHeader(titleKey: "owed.title", totalKey: "owed.total", total: overview.isEmpty ? nil : overview.total)
            .padding(.top, AssetSectionHeader.spaceAbove)
            .groundRows()
        if overview.isEmpty {
            EmptyAssetCard(symbolName: MoneyOwedCard.symbolName, titleKey: "owed.none", hintKey: "owed.none.hint", action: onAdd)
                .cardRows()
        } else if overview.active.isEmpty {
            Text("owed.allPaid")
                .foregroundStyle(Color(.inkSecondary))
                .groundRows()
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
                .cardRows()
        }
        if collapsedCount != nil {
            ShowAllRow(count: overview.active.count, isExpanded: $isExpanded)
                .groundRows()
                .id(AssetKind.moneyOwed)
        }
        if !overview.settled.isEmpty {
            SettledGroup(count: overview.settled.count, isExpanded: $showsSettled) {
                ForEach(overview.settled) { moneyOwed in
                    row(moneyOwed)
                }
            }
            .cardRows()
        }
    }

    // MARK: - Subviews

    /// A card that opens the form and swipes to delete.
    private func row(_ moneyOwed: MoneyOwed) -> some View {
        AssetRowButton(onOpen: { onOpen(moneyOwed) }, onDelete: { onDelete(moneyOwed) }) {
            MoneyOwedCard(moneyOwed: moneyOwed, today: today, calendar: calendar)
        }
    }

    // MARK: - Compact list

    /// How many cards a folded list shows; nil when the list is too short to fold.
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

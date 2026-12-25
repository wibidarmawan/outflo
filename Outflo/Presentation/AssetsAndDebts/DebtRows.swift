//
//  DebtRows.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// The debts' rows in the list: the header, the cards and the paid-off ones folded away. Plain rows without a `Section`,
/// because every type shares one, or the types below would move a step later.
struct DebtRows: View {
    // MARK: - Properties

    let overview: DebtOverview
    /// Decides what is overdue and how many days are left.
    let today: Date
    let calendar: Calendar
    /// True while a long list shows every card.
    @Binding var isExpanded: Bool
    @Binding var showsPaidOff: Bool
    /// Called by the empty card.
    let onAdd: @MainActor () -> Void
    let onOpen: @MainActor (Debt) -> Void
    /// Called by the Mark as Paid swipe.
    let onPay: @MainActor (Debt) -> Void
    let onDelete: @MainActor (Debt) -> Void

    // MARK: - Body

    var body: some View {
        AssetSectionHeader(titleKey: "debts.title", totalKey: "debts.total", total: overview.isEmpty ? nil : overview.total)
            .groundRows()
        if overview.isEmpty {
            EmptyAssetCard(symbolName: DebtCard.symbolName, titleKey: "debts.none", hintKey: "debts.none.hint", action: onAdd)
                .cardRows()
        } else if overview.active.isEmpty {
            Text("debts.allPaid")
                .foregroundStyle(Color(.inkSecondary))
                .groundRows()
        }
        ForEach(shownDebts) { debt in
            row(debt)
                .swipeActions(edge: .leading) {
                    Button("debt.markPaid", systemImage: "checkmark") {
                        onPay(debt)
                    }
                    // The app's blue, not green: green means money in.
                    .tint(.accentColor)
                }
                .cardRows()
        }
        if collapsedCount != nil {
            ShowAllRow(count: overview.active.count, isExpanded: $isExpanded)
                .groundRows()
                .id(AssetKind.debts)
        }
        if !overview.paidOff.isEmpty {
            SettledGroup(count: overview.paidOff.count, isExpanded: $showsPaidOff) {
                ForEach(overview.paidOff) { debt in
                    row(debt)
                }
            }
            .cardRows()
        }
    }

    // MARK: - Subviews

    /// A card that opens the form and swipes to delete.
    private func row(_ debt: Debt) -> some View {
        AssetRowButton(onOpen: { onOpen(debt) }, onDelete: { onDelete(debt) }) {
            DebtCard(debt: debt, today: today, calendar: calendar)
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

    private var shownDebts: [Debt] {
        guard let collapsedCount, !isExpanded else {
            return overview.active
        }
        return Array(overview.active.prefix(collapsedCount))
    }
}

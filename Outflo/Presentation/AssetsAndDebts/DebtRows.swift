//
//  DebtRows.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// The debts' card: the header, the debts and the paid-off ones folded away. Plain rows without a `Section`,
/// because every type shares one, or the types below would move a step later.
struct DebtRows: View {
    // MARK: - Properties

    let overview: DebtOverview
    /// Decides what is overdue and how many days are left.
    let today: Date
    let calendar: Calendar
    /// True while a long list shows every item.
    @Binding var isExpanded: Bool
    @Binding var showsPaidOff: Bool
    /// Called by the empty row.
    let onAdd: @MainActor () -> Void
    let onOpen: @MainActor (Debt) -> Void
    /// Called by the Mark as Paid swipe.
    let onPay: @MainActor (Debt) -> Void
    let onDelete: @MainActor (Debt) -> Void

    // MARK: - Body

    var body: some View {
        AssetSectionHeader(titleKey: "debts.title", totalKey: "debts.total", total: overview.isEmpty ? nil : overview.total)
            .sectionCardRow(.top)
        if overview.isEmpty {
            EmptyAssetCard(symbolName: DebtCard.symbolName, titleKey: "debts.none", hintKey: "debts.none.hint", action: onAdd)
                .sectionCardRow(.bottom)
        } else if overview.active.isEmpty {
            Text("debts.allPaid")
                .foregroundStyle(Color(.inkSecondary))
                .sectionCardRow(.middle)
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
                .sectionCardRow(
                    SectionCardPosition(isLast: cardEnd == .items && debt.id == shownDebts.last?.id),
                    line: debt.id == shownDebts.first?.id ? .none : .name
                )
        }
        if collapsedCount != nil {
            ShowAllRow(count: overview.active.count, isExpanded: $isExpanded)
                .sectionCardRow(SectionCardPosition(isLast: cardEnd == .showAll), line: .content)
                .id(AssetKind.debts)
        }
        if !overview.paidOff.isEmpty {
            SettledGroup(count: overview.paidOff.count, isLast: cardEnd == .settledLabel, isExpanded: $showsPaidOff) {
                ForEach(overview.paidOff) { debt in
                    row(debt)
                        .sectionCardRow(
                            SectionCardPosition(isLast: cardEnd == .settledItems && debt.id == overview.paidOff.last?.id),
                            line: .name
                        )
                }
            }
        }
    }

    // MARK: - Subviews

    /// A row that opens the form and swipes to delete.
    private func row(_ debt: Debt) -> some View {
        AssetRowButton(onOpen: { onOpen(debt) }, onDelete: { onDelete(debt) }) {
            DebtCard(debt: debt, today: today, calendar: calendar)
        }
    }

    // MARK: - Card

    /// The row that rounds the card's bottom.
    private var cardEnd: SectionCardEnd {
        SectionCardEnd(canFold: collapsedCount != nil, settledCount: overview.paidOff.count, showsSettled: showsPaidOff)
    }

    // MARK: - Compact list

    /// How many items a folded list shows; nil when the list is too short to fold.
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

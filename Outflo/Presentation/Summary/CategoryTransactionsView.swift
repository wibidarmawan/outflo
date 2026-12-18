//
//  CategoryTransactionsView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The transactions behind one Summary slice, bar or category row.
struct CategoryTransactionsView: View {
    // MARK: - Properties

    @State private var viewModel: CategoryTransactionsViewModel
    private let title: String
    @Environment(\.scenePhase) private var scenePhase

    /// Creates the list.
    /// - Parameter title: the category name or the day, shown inline in the navigation bar.
    init(viewModel: CategoryTransactionsViewModel, title: String) {
        _viewModel = State(initialValue: viewModel)
        self.title = title
    }

    // MARK: - Body

    var body: some View {
        List(viewModel.rows) { row in
            TransactionRow(row: row)
        }
        .listStyle(.insetGrouped)
        .overlay {
            if viewModel.hasLoaded && viewModel.rows.isEmpty {
                ContentUnavailableView("transactions.empty", systemImage: "list.bullet")
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                return
            }
            await viewModel.load()
        }
        .task {
            await viewModel.observeStoreChanges()
        }
    }
}

// MARK: - Row

/// One transaction: icon chip, place (or category), time with a pending dot, and amount.
private struct TransactionRow: View {
    // MARK: - Constants

    private static let pendingDotSize: CGFloat = 6

    // MARK: - Properties

    let row: CategoryTransactionsViewModel.Row
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the amount moves under the text instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            CategoryIcon(category: row.category)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.transaction.place ?? CategoryDisplayName.name(for: row.category, language: language))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if row.transaction.status == .pending {
                        Circle()
                            .fill(.red)
                            .frame(width: Self.pendingDotSize, height: Self.pendingDotSize)
                            .accessibilityLabel(Text("transactions.pending"))
                    }
                    Text(row.transaction.date, format: .dateTime.day().month(.abbreviated).hour().minute())
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            if !isStacked {
                Spacer(minLength: 8)
            }
            Text(MoneyFormatter.string(row.transaction.amount ?? 0, language: language))
                .fontWeight(.medium)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

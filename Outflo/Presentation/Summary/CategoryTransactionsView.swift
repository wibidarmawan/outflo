//
//  CategoryTransactionsView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The transactions behind one Summary calendar day, slice, bar or row.
struct CategoryTransactionsView: View {
    // MARK: - Constants

    private static let filterSymbol = "line.3.horizontal.decrease"

    // MARK: - Properties

    @State private var viewModel: CategoryTransactionsViewModel
    @State private var formViewModel: TransactionFormViewModel?
    @State private var isFiltering = false
    private let title: String
    private let scope: TransactionScope
    private let makeFormViewModel: @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the list.
    /// - Parameters:
    ///   - title: the category name or the day, shown inline in the navigation bar.
    ///   - scope: what the list holds; the rows leave out what the title already says.
    ///   - makeFormViewModel: builds the ViewModel of the edit sheet a tapped row opens.
    init(
        viewModel: CategoryTransactionsViewModel,
        title: String,
        scope: TransactionScope,
        makeFormViewModel: @escaping @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    ) {
        _viewModel = State(initialValue: viewModel)
        self.title = title
        self.scope = scope
        self.makeFormViewModel = makeFormViewModel
    }

    // MARK: - Body

    var body: some View {
        List {
            if viewModel.showsTotal {
                DayTotalRow(
                    total: viewModel.total,
                    visibleCount: viewModel.rows.count,
                    transactionCount: viewModel.transactionCount,
                    isFiltered: viewModel.isFiltered
                )
                // The rows below show their amounts too, so hiding the total would keep nothing secret.
                .environment(\.hidesAmounts, false)
                .groundRows()
            }
            ForEach(viewModel.rows) { row in
                listRow(row)
                    .groundRows()
            }
        }
        .listStyle(.plain)
        .groundBackground()
        .overlay {
            if viewModel.hasLoaded && viewModel.transactionCount == 0 {
                ContentUnavailableView {
                    Label {
                        Text("transactions.empty")
                    } icon: {
                        EmptyStateIllustration(.illustrationTransactionsEmpty)
                    }
                }
            } else if viewModel.hasLoaded && viewModel.rows.isEmpty {
                nothingSelected
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if viewModel.canFilter {
                ToolbarItem(placement: .topBarTrailing) {
                    filterButton
                }
            }
        }
        .sheet(isPresented: $isFiltering) {
            CategoryFilterSheet(viewModel: viewModel)
                .environment(\.hidesAmounts, false)
                .limitedTextSize()
        }
        .sheet(item: $formViewModel) { formViewModel in
            TransactionFormView(viewModel: formViewModel)
                .limitedTextSize()
        }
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

    // MARK: - Filter

    /// Filled with the accent while a category is hidden.
    @ViewBuilder
    private var filterButton: some View {
        if viewModel.isFiltered {
            Button {
                isFiltering = true
            } label: {
                Label("filter.open", systemImage: Self.filterSymbol)
                    .foregroundStyle(Color(.ground))
            }
            .buttonStyle(.glassProminent)
            .accessibilityAddTraits(.isSelected)
        } else {
            Button("filter.open", systemImage: Self.filterSymbol) {
                isFiltering = true
            }
        }
    }

    /// Shown while every category is unselected.
    private var nothingSelected: some View {
        ContentUnavailableView {
            Text("filter.none")
        } actions: {
            Button("filter.showAll") {
                withAnimation(CategoryFilterMotion.change(reduceMotion: reduceMotion)) {
                    viewModel.selectAll()
                }
            }
        }
    }

    // MARK: - Rows

    /// Adjustments are not tappable; every other row opens the edit sheet.
    @ViewBuilder
    private func listRow(_ row: CategoryTransactionsViewModel.Row) -> some View {
        let transactionRow = TransactionRow(
            transaction: row.transaction,
            category: row.category,
            wallets: viewModel.walletsByID,
            dateFormat: dateFormat,
            headline: headline
        )
        if viewModel.canEdit(row.transaction) {
            Button {
                formViewModel = makeFormViewModel(.edit(row.transaction))
            } label: {
                transactionRow
            }
            .foregroundStyle(.primary)
        } else {
            transactionRow
        }
    }

    // MARK: - Row style

    /// A day list shows times only; a category list shows the day too.
    private var dateFormat: Date.FormatStyle {
        switch scope {
        case .category:
            TransactionRow.dayAndTime
        case .day:
            TransactionRow.timeOnly
        }
    }

    /// A category list leads with the note, since every row has the same category.
    private var headline: TransactionRow.Headline {
        switch scope {
        case .category:
            .note
        case .day:
            .category
        }
    }
}

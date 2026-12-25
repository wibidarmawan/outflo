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
    // MARK: - Properties

    @State private var viewModel: CategoryTransactionsViewModel
    @State private var formViewModel: TransactionFormViewModel?
    private let title: String
    private let scope: TransactionScope
    private let makeFormViewModel: @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    @Environment(\.scenePhase) private var scenePhase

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
        List(viewModel.rows) { row in
            listRow(row)
                .groundRows()
        }
        .listStyle(.plain)
        .groundBackground()
        .overlay {
            if viewModel.hasLoaded && viewModel.rows.isEmpty {
                ContentUnavailableView {
                    Label {
                        Text("transactions.empty")
                    } icon: {
                        EmptyStateIllustration(.illustrationTransactionsEmpty)
                    }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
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

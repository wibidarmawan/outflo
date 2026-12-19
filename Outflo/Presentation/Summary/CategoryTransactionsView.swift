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
            TransactionRow(transaction: row.transaction, category: row.category)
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

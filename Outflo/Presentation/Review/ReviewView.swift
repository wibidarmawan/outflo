//
//  ReviewView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The Review tab: pending transactions to confirm, fix or delete (spec 7.6b).
struct ReviewView: View {
    // MARK: - Constants

    /// A resolved string, not a key: the navigation bar keeps a key's old translation after an in-app language change.
    private static let titleKey = "tab.review"

    // MARK: - Properties

    @State private var viewModel: ReviewViewModel
    @State private var formViewModel: TransactionFormViewModel?
    @State private var pendingDeletion: Domain.Transaction?
    private let makeFormViewModel: @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase

    /// Creates the Review tab.
    /// - Parameter makeFormViewModel: builds the ViewModel of the sheet a tapped row opens.
    init(
        viewModel: ReviewViewModel,
        makeFormViewModel: @escaping @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    ) {
        _viewModel = State(initialValue: viewModel)
        self.makeFormViewModel = makeFormViewModel
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List(viewModel.rows) { transaction in
                row(transaction)
            }
            .listStyle(.insetGrouped)
            .overlay {
                if viewModel.hasLoaded && viewModel.rows.isEmpty {
                    ContentUnavailableView("review.empty.title", systemImage: "checkmark.circle", description: Text("review.empty.body"))
                }
            }
            .navigationTitle(Localizer.string(Self.titleKey, language: AppLanguage(locale: locale)))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("review.confirmAll") {
                        Task { await viewModel.confirmAll() }
                    }
                    .disabled(viewModel.confirmableCount == 0)
                }
            }
            // `presenting:` hands the action the swiped row, even if dismissing clears `pendingDeletion` first.
            // An alert, not a confirmation dialog: since iOS 26 a dialog is a popover anchored to the whole List.
            .alert("review.delete.title", isPresented: isConfirmingDeletion, presenting: pendingDeletion) { transaction in
                Button("review.delete", role: .destructive) {
                    Task { await viewModel.delete(transaction.id) }
                }
                Button("form.cancel", role: .cancel) {}
            } message: { _ in
                Text("review.delete.message")
            }
        }
        .sheet(item: $formViewModel) { formViewModel in
            TransactionFormView(viewModel: formViewModel)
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

    /// Adjustments are not tappable; every other row opens the review sheet. A row without an amount or a kind has no quick confirm.
    private func row(_ transaction: Domain.Transaction) -> some View {
        tappableRow(transaction)
            .swipeActions(edge: .leading) {
                if viewModel.canQuickConfirm(transaction) {
                    Button("review.confirm", systemImage: "checkmark") {
                        Task { await viewModel.confirm(transaction.id) }
                    }
                    // Gray, not green: system green belongs to Groceries.
                    .tint(.gray)
                }
            }
            .swipeActions(edge: .trailing) {
                // Not role .destructive: that role hides the row before the owner answers the dialog.
                Button("review.delete", systemImage: "trash") {
                    pendingDeletion = transaction
                }
                .tint(.red)
            }
    }

    @ViewBuilder
    private func tappableRow(_ transaction: Domain.Transaction) -> some View {
        let reviewRow = ReviewRow(transaction: transaction, category: viewModel.category(for: transaction), wallets: viewModel.walletsByID)
        if viewModel.canEdit(transaction) {
            Button {
                formViewModel = makeFormViewModel(.review(transaction))
            } label: {
                reviewRow
            }
            .foregroundStyle(.primary)
        } else {
            reviewRow
        }
    }

    // MARK: - Bindings

    private var isConfirmingDeletion: Binding<Bool> {
        Binding(
            get: { pendingDeletion != nil },
            set: { isShowing in
                if !isShowing {
                    pendingDeletion = nil
                }
            }
        )
    }
}

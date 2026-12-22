//
//  TransactionsView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The Transactions tab: the month's transactions by day, newest first (spec 7.6c).
struct TransactionsView: View {
    // MARK: - Constants

    /// A resolved string, not a key: the navigation bar keeps a key's old translation after an in-app language change.
    private static let titleKey = "tab.transactions"

    // MARK: - Properties

    @State private var viewModel: TransactionsViewModel
    @State private var formViewModel: TransactionFormViewModel?
    @State private var pendingDeletion: Domain.Transaction?
    private let makeFormViewModel: @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase

    /// Creates the Transactions tab.
    /// - Parameter makeFormViewModel: builds the ViewModel of the edit sheet a tapped row opens.
    init(
        viewModel: TransactionsViewModel,
        makeFormViewModel: @escaping @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    ) {
        _viewModel = State(initialValue: viewModel)
        self.makeFormViewModel = makeFormViewModel
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List {
                Section {
                    MonthStepper(
                        month: viewModel.month,
                        canGoToNextMonth: viewModel.canGoToNextMonth,
                        previousMonth: viewModel.previousMonth,
                        nextMonth: viewModel.nextMonth
                    )
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                ForEach(viewModel.sections) { section in
                    Section {
                        ForEach(section.transactions) { transaction in
                            row(transaction)
                        }
                    } header: {
                        Text(section.day, format: .dateTime.weekday(.wide).day().month(.wide))
                    }
                }
                .surfaceRows()
            }
            .listStyle(.insetGrouped)
            .groundBackground()
            .listSectionSpacing(.compact)
            .overlay {
                if viewModel.hasLoaded && viewModel.sections.isEmpty {
                    ContentUnavailableView("transactions.empty", systemImage: "list.bullet")
                }
            }
            .navigationTitle(Localizer.string(Self.titleKey, language: AppLanguage(locale: locale)))
            .navigationBarTitleDisplayMode(.large)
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
            await viewModel.refresh()
        }
        .task {
            await viewModel.observeStoreChanges()
        }
    }

    // MARK: - Rows

    /// Adjustments are not tappable; every other row opens the edit sheet. Every row swipes to delete.
    private func row(_ transaction: Domain.Transaction) -> some View {
        tappableRow(transaction)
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
        let transactionRow = TransactionRow(
            transaction: transaction,
            category: viewModel.category(for: transaction),
            wallets: viewModel.walletsByID,
            dateFormat: TransactionRow.timeOnly
        )
        if viewModel.canEdit(transaction) {
            Button {
                formViewModel = makeFormViewModel(.edit(transaction))
            } label: {
                transactionRow
            }
            .foregroundStyle(.primary)
        } else {
            transactionRow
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

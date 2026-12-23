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
    @State private var promosExpanded = false
    @State private var showingDeletePromosAlert = false
    /// The queue on screen; it follows the ViewModel's at the moments chosen in "Queue on screen" below.
    @State private var shownQueue = ReviewQueue()
    /// How many of the owner's actions are still saving.
    @State private var runningActionCount = 0
    /// The row whose form is open.
    @State private var openedTransactionID: UUID?
    private let makeFormViewModel: @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            List {
                if !shownQueue.matches.isEmpty {
                    Section {
                        ForEach(shownQueue.matches) { match in
                            TransferMatchCard(
                                match: match,
                                wallets: viewModel.walletsByID,
                                onMerge: { perform { await viewModel.merge(match) } },
                                onDismiss: { perform { await viewModel.dismiss(match) } }
                            )
                        }
                    }
                    .cardRows()
                }

                if !shownQueue.rows.isEmpty {
                    Section {
                        ForEach(shownQueue.rows) { transaction in
                            row(transaction)
                        }
                    }
                    .cardRows()
                }

                if !shownQueue.promoRows.isEmpty {
                    Section {
                        DisclosureGroup(isExpanded: $promosExpanded) {
                            ForEach(shownQueue.promoRows) { transaction in
                                row(transaction)
                            }
                            Button("review.promos.deleteAll", role: .destructive) {
                                showingDeletePromosAlert = true
                            }
                        } label: {
                            Text("review.promos \(shownQueue.promoRows.count)")
                                .foregroundStyle(Color(.inkSecondary))
                        }
                    }
                    .cardRows()
                }
            }
            .listStyle(.plain)
            .listRowSpacing(CardRowInset.spacing)
            .listSectionSpacing(CardRowInset.spacing)
            .contentMargins(.vertical, CardRowInset.spacing, for: .scrollContent)
            .groundBackground()
            .overlay {
                if viewModel.hasLoaded && viewModel.isEmpty && shownQueue.isEmpty {
                    ContentUnavailableView {
                        Label {
                            Text("review.empty.title")
                        } icon: {
                            EmptyStateIllustration(.illustrationReviewTidy)
                        }
                    } description: {
                        Text("review.empty.body")
                            .foregroundStyle(Color(.inkSecondary))
                    }
                }
            }
            .navigationTitle(Localizer.string(Self.titleKey, language: AppLanguage(locale: locale)))
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("review.confirmAll") {
                        perform { await viewModel.confirmAll() }
                    }
                    .tint(Color(.ink))
                    .disabled(viewModel.confirmableCount == 0)
                }
            }
            // `presenting:` hands the action the swiped row, even if dismissing clears `pendingDeletion` first.
            // An alert, not a confirmation dialog: since iOS 26 a dialog is a popover anchored to the whole List.
            .alert("review.delete.title", isPresented: isConfirmingDeletion, presenting: pendingDeletion) { transaction in
                Button("review.delete", role: .destructive) {
                    perform { await viewModel.delete(transaction.id) }
                }
                Button("form.cancel", role: .cancel) {}
            } message: { _ in
                Text("review.delete.message")
            }
            .alert("review.promos.delete.title", isPresented: $showingDeletePromosAlert) {
                Button("review.delete", role: .destructive) {
                    perform { await viewModel.deleteAllPromos() }
                }
                Button("form.cancel", role: .cancel) {}
            } message: {
                Text("review.promos.delete.message")
            }
        }
        .sheet(item: $formViewModel, onDismiss: showQueueAfterForm) { formViewModel in
            TransactionFormView(viewModel: formViewModel)
        }
        .onChange(of: loadedQueue, initial: true) {
            guard runningActionCount == 0, openedTransactionID == nil else {
                return
            }
            showLoadedQueue(animated: false)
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
                        perform { await viewModel.confirm(transaction.id) }
                    }
                    // The app's blue, not green: green means money in.
                    .tint(.accentColor)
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
        let showsOwnTransferMark = viewModel.showsOwnTransferMark(transaction)
        let reviewRow = ReviewRow(
            transaction: transaction,
            category: viewModel.category(for: transaction),
            wallets: viewModel.walletsByID,
            showsOwnTransferMark: showsOwnTransferMark
        )
        if viewModel.canEdit(transaction) {
            Button {
                let mode: TransactionFormViewModel.Mode = showsOwnTransferMark
                    ? .reviewAsTransfer(transaction)
                    : .review(transaction)
                openedTransactionID = transaction.id
                formViewModel = makeFormViewModel(mode)
            } label: {
                reviewRow
            }
            .foregroundStyle(.primary)
        } else {
            reviewRow
        }
    }

    // MARK: - Queue on screen

    // Every save reloads the queue, whoever made it. Rows move only for the owner's own action, so the list waits
    // for that action to finish and then changes once, animated; anything else shows at once without motion.

    /// The queue the ViewModel loaded last.
    private var loadedQueue: ReviewQueue {
        ReviewQueue(matches: viewModel.matches, rows: viewModel.rows, promoRows: viewModel.promoRows)
    }

    /// Runs an owner's action, then lets its rows leave and the rest close up.
    private func perform(_ action: @escaping @MainActor () async -> Void) {
        runningActionCount += 1
        Task {
            await action()
            runningActionCount -= 1
            showLoadedQueue(animated: true)
        }
    }

    /// Shows what changed behind the form; animated only when the opened row was dealt with there.
    private func showQueueAfterForm() {
        guard let openedID = openedTransactionID else {
            return
        }
        openedTransactionID = nil
        showLoadedQueue(animated: !loadedQueue.contains(openedID))
    }

    private func showLoadedQueue(animated: Bool) {
        guard shownQueue != loadedQueue else {
            return
        }
        withAnimation(animated && !reduceMotion ? .default : nil) {
            shownQueue = loadedQueue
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

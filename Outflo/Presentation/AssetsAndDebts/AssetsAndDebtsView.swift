//
//  AssetsAndDebtsView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

/// The Assets & Debts tab: one section per type, for now only Debts, with a card per debt and the paid-off ones folded away.
struct AssetsAndDebtsView: View {
    // MARK: - Types

    /// The sheet that is open.
    private enum DebtSheet: Identifiable {
        case form(DebtFormViewModel), payment(DebtPaymentViewModel)

        var id: ObjectIdentifier {
            switch self {
            case .form(let viewModel): viewModel.id
            case .payment(let viewModel): viewModel.id
            }
        }
    }

    // MARK: - Constants

    /// A resolved string, not a key: the navigation bar keeps a key's old translation after an in-app language change.
    private static let titleKey = "tab.assetsAndDebts"
    private static let cardSpacing: CGFloat = 10

    // MARK: - Properties

    @State private var viewModel: AssetsAndDebtsViewModel
    /// The list on screen; nil until the first load. It follows the ViewModel's at the moments chosen in "List on screen".
    @State private var shownOverview: DebtOverview?
    /// True from the moment the owner starts a change until the list has shown it.
    @State private var isHoldingList = false
    @State private var sheet: DebtSheet?
    @State private var pendingDeletion: Debt?
    @State private var showsPaidOff = false
    private let makeFormViewModel: @MainActor (Debt?, [DebtPayment]) -> DebtFormViewModel
    private let makePaymentViewModel: @MainActor (Debt) -> DebtPaymentViewModel
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the Assets & Debts tab.
    /// - Parameters:
    ///   - makeFormViewModel: builds the ViewModel of the sheet that edits a debt with its payments, or adds one for nil.
    ///   - makePaymentViewModel: builds the ViewModel that records a payment on a debt.
    init(
        viewModel: AssetsAndDebtsViewModel,
        makeFormViewModel: @escaping @MainActor (Debt?, [DebtPayment]) -> DebtFormViewModel,
        makePaymentViewModel: @escaping @MainActor (Debt) -> DebtPaymentViewModel
    ) {
        _viewModel = State(initialValue: viewModel)
        self.makeFormViewModel = makeFormViewModel
        self.makePaymentViewModel = makePaymentViewModel
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List {
                if let shownOverview, !shownOverview.isEmpty {
                    debtSection(shownOverview)
                }
            }
            .listStyle(.plain)
            .listRowSpacing(Self.cardSpacing)
            .listSectionSpacing(Self.cardSpacing)
            .groundBackground()
            .overlay {
                if let shownOverview, shownOverview.isEmpty {
                    emptyState
                        .transition(.opacity)
                }
            }
            .navigationTitle(Localizer.string(Self.titleKey, language: AppLanguage(locale: locale)))
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar { toolbar }
            // `presenting:` hands the action the swiped debt, even if dismissing clears `pendingDeletion` first.
            // An alert, not a confirmation dialog: since iOS 26 a dialog is a popover anchored to the whole List.
            .alert(deletionTitle, isPresented: isConfirmingDeletion, presenting: pendingDeletion) { debt in
                Button("review.delete", role: .destructive) {
                    delete(debt)
                }
                Button("form.cancel", role: .cancel) {}
            } message: { _ in
                Text("debt.delete.message")
            }
        }
        .environment(\.hidesAmounts, viewModel.hidesAmounts)
        .sheet(item: $sheet, onDismiss: showOwnChange) { sheet in
            switch sheet {
            case .form(let formViewModel):
                DebtFormView(viewModel: formViewModel, makePaymentViewModel: makePaymentViewModel)
            case .payment(let paymentViewModel):
                DebtPaymentSheet(viewModel: paymentViewModel)
            }
        }
        .onChange(of: loadedOverview, initial: true) {
            guard !isHoldingList else {
                return
            }
            shownOverview = loadedOverview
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

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if let shownOverview, !shownOverview.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                AmountVisibilityButton(isHidden: viewModel.hidesAmounts, toggle: viewModel.toggleAmountVisibility)
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button(action: showNewDebt) {
                Label("debts.add", systemImage: "plus")
                    .foregroundStyle(Color(.ground))
            }
            .buttonStyle(.glassProminent)
        }
    }

    // MARK: - Debts

    /// One section, so a card can move between its neighbors in a single movement.
    private func debtSection(_ overview: DebtOverview) -> some View {
        Section {
            AssetSectionHeader(titleKey: "debts.title", totalKey: "debts.total", total: overview.total)
                .groundRows()
            if overview.active.isEmpty {
                Text("debts.allPaid")
                    .foregroundStyle(Color(.inkSecondary))
                    .groundRows()
            }
            ForEach(overview.active) { debt in
                row(debt)
                    .swipeActions(edge: .leading) {
                        Button("debt.markPaid", systemImage: "checkmark") {
                            openPayment(debt)
                        }
                        // The app's blue, not green: green means money in.
                        .tint(.accentColor)
                    }
                    .cardRows()
            }
            if !overview.paidOff.isEmpty {
                DisclosureGroup(isExpanded: $showsPaidOff) {
                    ForEach(overview.paidOff) { debt in
                        row(debt)
                    }
                } label: {
                    Text("debts.paidOff \(overview.paidOff.count)")
                        .foregroundStyle(Color(.inkSecondary))
                        .contentTransition(SummaryMotion.changingNumber(reduceMotion: reduceMotion))
                }
                .cardRows()
            }
        }
    }

    /// A card that opens the form and swipes to delete.
    private func row(_ debt: Debt) -> some View {
        Button {
            openForm(debt)
        } label: {
            DebtCard(debt: debt, today: viewModel.today, calendar: viewModel.calendar)
        }
        .foregroundStyle(.primary)
        .swipeActions(edge: .trailing) {
            // Not role .destructive: that role hides the row before the owner answers the dialog.
            Button("review.delete", systemImage: "trash") {
                pendingDeletion = debt
            }
            .tint(.red)
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("debts.empty.title", systemImage: DebtCard.symbolName)
        } description: {
            Text("debts.empty.body")
                .foregroundStyle(Color(.inkSecondary))
        } actions: {
            Button(action: showNewDebt) {
                Text("debts.add")
                    // The fill is the accent tint, so the title takes the background color to stay readable.
                    .foregroundStyle(Color(.ground))
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - List on screen

    // Every save reloads the ViewModel, also while a sheet still covers the list. The list therefore waits until the
    // sheet has closed and then changes once, animated; anything that changes on its own shows at once without motion.

    /// The list the ViewModel loaded last; nil before the first load.
    private var loadedOverview: DebtOverview? {
        viewModel.hasLoaded ? viewModel.overview : nil
    }

    /// Opens `newSheet` and holds the list until it has closed.
    private func open(_ newSheet: DebtSheet) {
        isHoldingList = true
        sheet = newSheet
    }

    // Both sheets open on the stored debt. The card may still show the one from before a payment while a sheet closes,
    // and saving a form filled with that would undo the payment.

    /// Opens the form once the debt's payments are read too, so nothing loads into the open sheet.
    private func openForm(_ debt: Debt) {
        Task {
            guard let current = await viewModel.currentDebtWithPayments(debt.id), sheet == nil else {
                return
            }
            open(.form(makeFormViewModel(current.debt, current.payments)))
        }
    }

    private func openPayment(_ debt: Debt) {
        Task {
            guard let current = await viewModel.currentDebt(debt.id), sheet == nil else {
                return
            }
            open(.payment(makePaymentViewModel(current)))
        }
    }

    /// Shows what the owner changed in the sheet that has just closed.
    private func showOwnChange() {
        Task {
            await viewModel.load()
            showLoadedOverview()
        }
    }

    private func delete(_ debt: Debt) {
        isHoldingList = true
        Task {
            await viewModel.delete(debt.id)
            showLoadedOverview()
        }
    }

    private func showLoadedOverview() {
        withAnimation(AssetsAndDebtsMotion.listChange(reduceMotion: reduceMotion)) {
            shownOverview = loadedOverview
        }
        // The owner may have opened another sheet meanwhile, which holds the list again.
        isHoldingList = sheet != nil
    }

    // MARK: - Actions

    private func showNewDebt() {
        open(.form(makeFormViewModel(nil, [])))
    }

    // MARK: - Text

    private var deletionTitle: Text {
        Text("form.category.delete.title \(pendingDeletion?.name ?? "")")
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

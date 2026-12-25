//
//  AssetsAndDebtsView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

/// The Assets & Debts tab: the debts, the money owed to the owner and the fixed assets, with a card per type and the
/// paid-off ones folded away.
struct AssetsAndDebtsView: View {
    // MARK: - Types

    /// The sheet that is open.
    private enum AssetSheet: Identifiable {
        case debtForm(DebtFormViewModel), debtPayment(DebtPaymentViewModel)
        case moneyOwedForm(MoneyOwedFormViewModel), moneyReceived(MoneyReceivedViewModel)
        case fixedAssetForm(FixedAssetFormViewModel)

        var id: ObjectIdentifier {
            switch self {
            case .debtForm(let viewModel): viewModel.id
            case .debtPayment(let viewModel): viewModel.id
            case .moneyOwedForm(let viewModel): viewModel.id
            case .moneyReceived(let viewModel): viewModel.id
            case .fixedAssetForm(let viewModel): viewModel.id
            }
        }
    }

    // MARK: - Constants

    /// A resolved string, not a key: the navigation bar keeps a key's old translation after an in-app language change.
    private static let titleKey = "tab.assetsAndDebts"
    /// The rows of a card touch; `sectionCardRow` leaves the space between two cards.
    private static let rowSpacing: CGFloat = 0

    // MARK: - Properties

    @State private var viewModel: AssetsAndDebtsViewModel
    /// The lists on screen; nil until the first load. They follow the ViewModel's at the moments chosen in "List on screen".
    @State private var shownContent: AssetsOverview?
    /// True from the moment the owner starts a change until the list has shown it.
    @State private var isHoldingList = false
    @State private var sheet: AssetSheet?
    @State private var pendingDeletion: AssetItem?
    /// True while a long list shows every item; all are folded again at the next launch.
    @State private var showsAllDebts = false
    @State private var showsAllMoneyOwed = false
    @State private var showsAllFixedAssets = false
    @State private var showsPaidOff = false
    @State private var showsSettledMoneyOwed = false
    private let sheets: AssetSheetFactory
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the Assets & Debts tab.
    /// - Parameter sheets: builds the ViewModels of the sheets this screen opens.
    init(viewModel: AssetsAndDebtsViewModel, sheets: AssetSheetFactory) {
        _viewModel = State(initialValue: viewModel)
        self.sheets = sheets
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    if let shownContent {
                        rows(shownContent)
                    }
                }
                .listStyle(.plain)
                .listRowSpacing(Self.rowSpacing)
                .listSectionSpacing(Self.rowSpacing)
                .groundBackground()
                .onChange(of: showsAllDebts) {
                    if !showsAllDebts {
                        keepShowAllRowOnScreen(of: .debts, proxy: proxy)
                    }
                }
                .onChange(of: showsAllMoneyOwed) {
                    if !showsAllMoneyOwed {
                        keepShowAllRowOnScreen(of: .moneyOwed, proxy: proxy)
                    }
                }
                .onChange(of: showsAllFixedAssets) {
                    if !showsAllFixedAssets {
                        keepShowAllRowOnScreen(of: .fixedAssets, proxy: proxy)
                    }
                }
            }
            .navigationTitle(Localizer.string(Self.titleKey, language: AppLanguage(locale: locale)))
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar { toolbar }
            // `presenting:` hands the action the swiped item, even if dismissing clears `pendingDeletion` first.
            // An alert, not a confirmation dialog: since iOS 26 a dialog is a popover anchored to the whole List.
            .alert(deletionTitle, isPresented: isConfirmingDeletion, presenting: pendingDeletion) { item in
                Button("review.delete", role: .destructive) {
                    delete(item)
                }
                Button("form.cancel", role: .cancel) {}
            } message: { item in
                Text(item.deletionMessageKey)
            }
        }
        .environment(\.hidesAmounts, viewModel.hidesAmounts)
        .sheet(item: $sheet, onDismiss: showOwnChange) { sheet in
            Group {
                switch sheet {
                case .debtForm(let formViewModel):
                    DebtFormView(viewModel: formViewModel, makePaymentViewModel: sheets.makeDebtPayment)
                case .debtPayment(let paymentViewModel):
                    DebtPaymentSheet(viewModel: paymentViewModel)
                case .moneyOwedForm(let formViewModel):
                    MoneyOwedFormView(viewModel: formViewModel, makeReceiptViewModel: sheets.makeMoneyReceived)
                case .moneyReceived(let receiptViewModel):
                    MoneyReceivedSheet(viewModel: receiptViewModel)
                case .fixedAssetForm(let formViewModel):
                    FixedAssetFormView(viewModel: formViewModel)
                }
            }
            .limitedTextSize()
        }
        .onChange(of: loadedContent, initial: true) {
            guard !isHoldingList else {
                return
            }
            shownContent = loadedContent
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
        if let shownContent, !shownContent.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                AmountVisibilityButton(isHidden: viewModel.hidesAmounts, toggle: viewModel.toggleAmountVisibility)
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("debts.add", systemImage: DebtCard.symbolName, action: showNewDebt)
                Button("owed.add", systemImage: MoneyOwedCard.symbolName, action: showNewMoneyOwed)
                Button("fixedAssets.add", systemImage: FixedAssetCard.symbolName, action: showNewFixedAsset)
            } label: {
                Label("assets.add", systemImage: "plus")
                    .foregroundStyle(Color(.ground))
            }
            .buttonStyle(.glassProminent)
        }
    }

    // MARK: - Rows

    /// One section for every type, so a row can move between its neighbors, and the types below move with it, in a single movement.
    private func rows(_ content: AssetsOverview) -> some View {
        Section {
            DebtRows(
                overview: content.debts,
                today: viewModel.today,
                calendar: viewModel.calendar,
                isExpanded: $showsAllDebts,
                showsPaidOff: $showsPaidOff,
                onAdd: showNewDebt,
                onOpen: openForm,
                onPay: openPayment,
                onDelete: { pendingDeletion = .debt($0) }
            )
            MoneyOwedRows(
                overview: content.moneyOwed,
                today: viewModel.today,
                calendar: viewModel.calendar,
                isExpanded: $showsAllMoneyOwed,
                showsSettled: $showsSettledMoneyOwed,
                onAdd: showNewMoneyOwed,
                onOpen: openForm,
                onReceive: openReceipt,
                onDelete: { pendingDeletion = .moneyOwed($0) }
            )
            FixedAssetRows(
                overview: content.fixedAssets,
                calendar: viewModel.calendar,
                isExpanded: $showsAllFixedAssets,
                onAdd: showNewFixedAsset,
                onOpen: openForm,
                onDelete: { pendingDeletion = .fixedAsset($0) }
            )
        }
    }

    /// Scrolls to the "Show All" row of a list that has just been folded, if its rows took it off screen.
    /// It runs after the change: while they are still there the row is on screen, and scrolling to it does nothing.
    private func keepShowAllRowOnScreen(of kind: AssetKind, proxy: ScrollViewProxy) {
        withAnimation(AssetsAndDebtsMotion.listChange(reduceMotion: reduceMotion)) {
            proxy.scrollTo(kind)
        }
    }

    // MARK: - List on screen

    // Every save reloads the ViewModel, also while a sheet still covers the list. The list therefore waits until the
    // sheet has closed and then changes once, animated; anything that changes on its own shows at once without motion.
    // Every type is held and swapped together, and only the one that differs moves.

    /// What the ViewModel loaded last; nil before the first load.
    private var loadedContent: AssetsOverview? {
        viewModel.hasLoaded ? viewModel.content : nil
    }

    /// Opens `newSheet` and holds the list until it has closed.
    private func open(_ newSheet: AssetSheet) {
        isHoldingList = true
        sheet = newSheet
    }

    // Every sheet opens on the stored item. The row may still show the one from before a payment while a sheet closes,
    // and saving a form filled with that would undo the payment.

    /// Opens the form once the debt's payments are read too, so nothing loads into the open sheet.
    private func openForm(_ debt: Debt) {
        Task {
            guard let current = await viewModel.currentDebtWithPayments(debt.id), sheet == nil else {
                return
            }
            open(.debtForm(sheets.makeDebtForm(current.debt, current.payments)))
        }
    }

    private func openPayment(_ debt: Debt) {
        Task {
            guard let current = await viewModel.currentDebt(debt.id), sheet == nil else {
                return
            }
            open(.debtPayment(sheets.makeDebtPayment(current)))
        }
    }

    private func openForm(_ moneyOwed: MoneyOwed) {
        Task {
            guard let current = await viewModel.currentMoneyOwed(moneyOwed.id), sheet == nil else {
                return
            }
            open(.moneyOwedForm(sheets.makeMoneyOwedForm(current)))
        }
    }

    private func openReceipt(_ moneyOwed: MoneyOwed) {
        Task {
            guard let current = await viewModel.currentMoneyOwed(moneyOwed.id), sheet == nil else {
                return
            }
            open(.moneyReceived(sheets.makeMoneyReceived(current)))
        }
    }

    private func openForm(_ fixedAsset: FixedAsset) {
        Task {
            guard let current = await viewModel.currentFixedAsset(fixedAsset.id), sheet == nil else {
                return
            }
            open(.fixedAssetForm(sheets.makeFixedAssetForm(current)))
        }
    }

    /// Shows what the owner changed in the sheet that has just closed.
    private func showOwnChange() {
        Task {
            await viewModel.load()
            showLoadedContent()
        }
    }

    private func delete(_ item: AssetItem) {
        isHoldingList = true
        Task {
            await viewModel.delete(item)
            showLoadedContent()
        }
    }

    private func showLoadedContent() {
        withAnimation(AssetsAndDebtsMotion.listChange(reduceMotion: reduceMotion)) {
            shownContent = loadedContent
        }
        // The owner may have opened another sheet meanwhile, which holds the list again.
        isHoldingList = sheet != nil
    }

    // MARK: - Actions

    private func showNewDebt() {
        open(.debtForm(sheets.makeDebtForm(nil, [])))
    }

    private func showNewMoneyOwed() {
        open(.moneyOwedForm(sheets.makeMoneyOwedForm(nil)))
    }

    private func showNewFixedAsset() {
        open(.fixedAssetForm(sheets.makeFixedAssetForm(nil)))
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

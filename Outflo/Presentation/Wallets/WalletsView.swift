//
//  WalletsView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import SwiftUI

/// The Wallets tab: the total balance above every wallet with its balance.
struct WalletsView: View {
    // MARK: - Constants

    /// A resolved string, not a key: the navigation bar keeps a key's old translation after an in-app language change.
    private static let titleKey = "tab.wallets"
    private static let emptySymbol = "wallet.bifold"

    // MARK: - Properties

    @State private var viewModel: WalletsViewModel
    @State private var addWalletViewModel: AddWalletViewModel?
    private let makeAddWalletViewModel: @MainActor () -> AddWalletViewModel
    private let makeDetailViewModel: @MainActor (UUID) -> WalletDetailViewModel
    private let makeFormViewModel: @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase

    /// Creates the Wallets tab.
    /// - Parameters:
    ///   - makeAddWalletViewModel: builds the ViewModel of the Add Wallet sheet.
    ///   - makeDetailViewModel: builds the ViewModel of the wallet a row opens.
    ///   - makeFormViewModel: builds the ViewModel of the edit sheet a history row opens.
    init(
        viewModel: WalletsViewModel,
        makeAddWalletViewModel: @escaping @MainActor () -> AddWalletViewModel,
        makeDetailViewModel: @escaping @MainActor (UUID) -> WalletDetailViewModel,
        makeFormViewModel: @escaping @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    ) {
        _viewModel = State(initialValue: viewModel)
        self.makeAddWalletViewModel = makeAddWalletViewModel
        self.makeDetailViewModel = makeDetailViewModel
        self.makeFormViewModel = makeFormViewModel
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List {
                if !viewModel.balances.isEmpty {
                    totalSection
                    Section {
                        ForEach(viewModel.balances, id: \.wallet.id) { walletBalance in
                            NavigationLink(value: walletBalance.wallet.id) {
                                WalletBalanceRow(walletBalance: walletBalance)
                            }
                        }
                    }
                    .surfaceRows()
                }
            }
            .listStyle(.insetGrouped)
            .groundBackground()
            .overlay {
                if viewModel.hasLoaded && viewModel.balances.isEmpty {
                    emptyState
                }
            }
            .navigationTitle(Localizer.string(Self.titleKey, language: AppLanguage(locale: locale)))
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: UUID.self) { walletID in
                WalletDetailView(viewModel: makeDetailViewModel(walletID), makeFormViewModel: makeFormViewModel)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("wallets.add", systemImage: "plus", action: showAddWallet)
                }
            }
        }
        .sheet(item: $addWalletViewModel) { addWalletViewModel in
            AddWalletView(viewModel: addWalletViewModel)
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

    // MARK: - Subviews

    /// The total as the hero amount, named below it, on the screen ground.
    private var totalSection: some View {
        Section {
            BalanceHeader(amount: viewModel.total, captionKey: "wallets.total")
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("tab.wallets", systemImage: Self.emptySymbol)
        } description: {
            Text("wallets.empty")
        } actions: {
            Button(action: showAddWallet) {
                Text("wallets.add")
                    // The fill is the accent tint, so the title takes the background color to stay readable.
                    .foregroundStyle(.background)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - Actions

    private func showAddWallet() {
        addWalletViewModel = makeAddWalletViewModel()
    }
}

// MARK: - Balance header

/// A hero balance with its name in footnote gray below; a negative balance shows a minus sign, never red.
struct BalanceHeader: View {
    // MARK: - Constants

    /// A long balance shrinks this far before it truncates.
    private static let minimumScale: CGFloat = 0.7

    // MARK: - Properties

    let amount: Decimal
    let captionKey: LocalizedStringKey
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: MoneyFormatter.signedString(amount, language: AppLanguage(locale: locale)))
                .font(.title.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(Self.minimumScale)
            Text(captionKey)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Wallet row

/// A wallet: chip, display name, and its balance trailing in tabular digits; stacked at accessibility text sizes.
private struct WalletBalanceRow: View {
    // MARK: - Properties

    let walletBalance: WalletBalance
    @Environment(\.locale) private var locale
    /// At accessibility text sizes the balance moves under the name instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            WalletIcon(wallet: walletBalance.wallet)
                .accessibilityHidden(true)
            Text(verbatim: WalletDisplayName.name(for: walletBalance.wallet, language: language))
                .lineLimit(isStacked ? nil : 1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: MoneyFormatter.signedString(walletBalance.balance, language: language))
                .fontWeight(.medium)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

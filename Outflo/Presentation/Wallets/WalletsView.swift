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
    private static let cardSpacing: CGFloat = 10

    // MARK: - Properties

    @State private var viewModel: WalletsViewModel
    @State private var addWalletViewModel: AddWalletViewModel?
    /// The wallet whose detail is open.
    @State private var path: [UUID] = []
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
        NavigationStack(path: $path) {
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
                    .cardRows()
                }
            }
            .listStyle(.plain)
            .listRowSpacing(Self.cardSpacing)
            .listSectionSpacing(Self.cardSpacing)
            .groundBackground()
            .overlay {
                if viewModel.hasLoaded && viewModel.balances.isEmpty {
                    emptyState
                }
            }
            .tabBarStaysWithRoot(isScreenOpen: !path.isEmpty)
            .navigationTitle(Localizer.string(Self.titleKey, language: AppLanguage(locale: locale)))
            .toolbarTitleDisplayMode(.inlineLarge)
            .navigationDestination(for: UUID.self) { walletID in
                WalletDetailView(viewModel: makeDetailViewModel(walletID), makeFormViewModel: makeFormViewModel)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: showAddWallet) {
                        Label("wallets.add", systemImage: "plus")
                            .foregroundStyle(Color(.ground))
                    }
                    .buttonStyle(.glassProminent)
                }
            }
        }
        .environment(\.hidesAmounts, viewModel.hidesAmounts)
        .sheet(item: $addWalletViewModel) { addWalletViewModel in
            AddWalletView(viewModel: addWalletViewModel)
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

    // MARK: - Subviews

    /// The total as the hero amount, named below it, on the screen ground.
    private var totalSection: some View {
        Section {
            BalanceHeader(amount: viewModel.total, captionKey: "wallets.total", toggleAmounts: viewModel.toggleAmountVisibility)
        }
        .groundRows()
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label {
                Text("tab.wallets")
            } icon: {
                EmptyStateIllustration(.illustrationWalletsEmpty)
            }
        } description: {
            Text("wallets.empty")
                .foregroundStyle(Color(.inkSecondary))
        } actions: {
            Button(action: showAddWallet) {
                Text("wallets.add")
                    // The fill is the accent tint, so the title takes the background color to stay readable.
                    .foregroundStyle(Color(.ground))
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

/// A hero balance with the eye at the trailing edge and its name in secondary ink below; a negative balance shows a minus sign, never red.
struct BalanceHeader: View {
    // MARK: - Constants

    /// A long balance shrinks this far before it truncates.
    private static let minimumScale: CGFloat = 0.5
    private static let buttonSpacing: CGFloat = 4

    // MARK: - Properties

    let amount: Decimal
    let captionKey: LocalizedStringKey
    /// The wallet whose opening balance and its time are shown below; nil shows none.
    var openingWallet: Wallet?
    /// Called when the eye is tapped.
    let toggleAmounts: @MainActor () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var fontSize: CGFloat = 44
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts

    // MARK: - Body

    var body: some View {
        let language = AppLanguage(locale: locale)
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Self.buttonSpacing) {
                Text(verbatim: mask.shown(MoneyFormatter.plainSigned(amount, language: language)))
                    .font(.system(size: fontSize, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color(.ink))
                    .lineLimit(1)
                    .minimumScaleFactor(Self.minimumScale)
                    .contentTransition(.opacity)
                    // Full width, so the eye stays in place when the amount turns into dots.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(Text(captionKey))
                    .accessibilityValue(Text(verbatim: mask.spoken(MoneyFormatter.signedString(amount, language: language))))
                AmountVisibilityButton(isHidden: hidesAmounts, toggle: toggleAmounts)
            }
            Text(captionKey)
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
                .accessibilityHidden(true)
            if let openingWallet {
                openingText(openingWallet, amount: mask.shown(MoneyFormatter.plainSigned(openingWallet.openingBalance, language: language)))
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                    .accessibilityLabel(
                        openingText(
                            openingWallet,
                            amount: mask.spoken(MoneyFormatter.signedString(openingWallet.openingBalance, language: language))
                        )
                    )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Not combined: the eye has to stay a button of its own.
        .accessibilityElement(children: .contain)
    }

    // MARK: - Text

    /// Hides the amounts while the owner wants that.
    private var mask: AmountMask {
        AmountMask(isHidden: hidesAmounts, language: AppLanguage(locale: locale))
    }

    /// "Opening balance 1,000,000, from Dec 23, 2026 at 11:05 AM".
    private func openingText(_ wallet: Wallet, amount: String) -> Text {
        Text("wallet.balance.opening \(amount) \(WalletStartDate.string(wallet, locale: locale))")
    }
}

/// When a wallet's opening balance was set; what is older doesn't change the balance.
enum WalletStartDate {
    /// Returns the day with its year and the time, such as "Dec 23, 2026 at 11:05 AM".
    static func string(_ wallet: Wallet, locale: Locale) -> String {
        wallet.balanceStartDate.formatted(.dateTime.day().month(.abbreviated).year().hour().minute().locale(locale))
    }
}

// MARK: - Wallet row

/// A wallet: chip, display name, and its balance trailing in tabular digits; stacked at accessibility text sizes.
struct WalletBalanceRow: View {
    // MARK: - Constants

    private static let lineSpacing: CGFloat = 2
    /// Lets a very long balance shrink instead of losing its last digits.
    private static let balanceMinimumScale: CGFloat = 0.6

    // MARK: - Properties

    let walletBalance: WalletBalance
    /// The chip's side length at the default text size.
    var iconSize: CGFloat = 46
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts
    /// At accessibility text sizes the balance moves under the name instead of squeezing it.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Body

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            WalletIcon(wallet: walletBalance.wallet, size: iconSize)
                .accessibilityHidden(true)
            Group {
                if isStacked {
                    stackedText
                } else {
                    // A long name keeps all its letters: the balance drops under it.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            name
                                .frame(maxWidth: .infinity, alignment: .leading)
                            balance
                                .layoutPriority(1)
                        }
                        stackedText
                    }
                }
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(Color(.ink))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Subviews

    private var stackedText: some View {
        VStack(alignment: .leading, spacing: Self.lineSpacing) {
            name
                .fixedSize(horizontal: false, vertical: true)
            balance
        }
    }

    private var name: some View {
        Text(verbatim: WalletDisplayName.name(for: walletBalance.wallet, language: AppLanguage(locale: locale)))
    }

    private var balance: some View {
        let language = AppLanguage(locale: locale)
        return Text(verbatim: mask.shown(MoneyFormatter.plainSigned(walletBalance.balance, language: language)))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(Self.balanceMinimumScale)
            .contentTransition(.opacity)
            .accessibilityLabel(Text(verbatim: mask.spoken(MoneyFormatter.signedString(walletBalance.balance, language: language))))
    }

    // MARK: - Text

    /// Hides the amounts while the owner wants that.
    private var mask: AmountMask {
        AmountMask(isHidden: hidesAmounts, language: AppLanguage(locale: locale))
    }
}

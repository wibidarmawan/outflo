//
//  OnboardingView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import SwiftUI

/// The full-screen first-run walkthrough: swipeable pages, Skip on every page, and one fixed primary button.
struct OnboardingView: View {
    // MARK: - Constants

    /// Between the page dots and the primary button.
    private static let dotsSpacing: CGFloat = 10

    // MARK: - Properties

    @Bindable var viewModel: OnboardingViewModel
    let makeAddWalletViewModel: () -> AddWalletViewModel
    @State private var isAddingWallet = false
    @State private var isShowingShortcutSetup = false
    @State private var isShowingFailure = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        NavigationStack {
            TabView(selection: $viewModel.page) {
                OnboardingPage(titleKey: "onboarding.howItWorks.title", bodyKey: "onboarding.howItWorks.body") {
                    HowItWorksIllustration()
                }
                .tag(OnboardingViewModel.Page.howItWorks)

                OnboardingPage(titleKey: "onboarding.wallets.title", bodyKey: "onboarding.wallets.body") {
                    WalletsStepContent(wallets: viewModel.wallets) {
                        isAddingWallet = true
                    }
                }
                .tag(OnboardingViewModel.Page.addWallets)

                OnboardingPage(titleKey: "onboarding.categories.title", bodyKey: "onboarding.categories.body") {
                    CategoryPresetGrid(selection: $viewModel.selection)
                        .disabled(viewModel.isFinishing)
                }
                .tag(OnboardingViewModel.Page.chooseCategories)

                OnboardingPage(titleKey: "onboarding.automation.title", bodyKey: "onboarding.automation.body") {
                    AutomationSteps {
                        isShowingShortcutSetup = true
                    }
                }
                .tag(OnboardingViewModel.Page.setUpAutomation)

                OnboardingPage(titleKey: "onboarding.badge.title", bodyKey: "onboarding.badge.body") {
                    BadgeIllustration()
                }
                .tag(OnboardingViewModel.Page.badgePermission)
            }
            // The system's dots are white on light gray in Light, so `PageDots` stands in for them.
            .tabViewStyle(.page(indexDisplayMode: .never))
            // Continue changes the page from code, which only slides inside an animation.
            .animation(reduceMotion ? nil : .default, value: viewModel.page)
            .background(Color(.ground))
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: Self.dotsSpacing) {
                    PageDots(page: $viewModel.page)
                    primaryButton
                }
                .padding()
                .background(Color(.ground))
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("onboarding.skip") {
                        Task { await skip() }
                    }
                    .tint(Color(.ink))
                    .disabled(viewModel.isFinishing)
                }
            }
            .sheet(isPresented: $isAddingWallet) {
                Task { await viewModel.loadWallets() }
            } content: {
                AddWalletView(viewModel: makeAddWalletViewModel())
            }
            .sheet(isPresented: $isShowingShortcutSetup) {
                ShortcutSetupSheet()
            }
            .alert("form.error.save", isPresented: $isShowingFailure) {
                Button("form.ok", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled()
        .task {
            await viewModel.loadWallets()
        }
    }

    // MARK: - Subviews

    /// One button that stays put while pages slide; only its title and action follow the page.
    private var primaryButton: some View {
        Button {
            Task { await primaryAction() }
        } label: {
            Text(primaryTitleKey)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                // On the accent fill the title takes the background color; a disabled button has no such fill.
                .foregroundStyle(viewModel.isFinishing ? Color(.inkSecondary) : Color(.ground))
                .contentTransition(.opacity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(viewModel.isFinishing)
        .animation(.default, value: viewModel.page)
        .animation(.default, value: viewModel.wallets.isEmpty)
    }

    private var primaryTitleKey: LocalizedStringKey {
        switch viewModel.page {
        case .addWallets:
            viewModel.wallets.isEmpty ? "onboarding.wallets.skip" : "onboarding.continue"
        case .howItWorks, .chooseCategories, .setUpAutomation:
            "onboarding.continue"
        case .badgePermission:
            "onboarding.badge.allow"
        }
    }

    // MARK: - Actions

    private func primaryAction() async {
        do {
            if viewModel.page == .badgePermission {
                try await viewModel.requestBadgePermission()
            } else {
                try await viewModel.next()
            }
        } catch {
            isShowingFailure = true
        }
    }

    private func skip() async {
        do {
            try await viewModel.skip()
        } catch {
            isShowingFailure = true
        }
    }
}

// MARK: - Page

/// One onboarding page: a title, one short paragraph, and its content.
private struct OnboardingPage<Content: View>: View {
    /// Space under the content so the last line clears the page dots.
    private static var pageIndicatorClearance: CGFloat { 16 }

    let titleKey: LocalizedStringKey
    let bodyKey: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(titleKey)
                    .font(.largeTitle.bold())
                    .foregroundStyle(Color(.ink))
                Text(bodyKey)
                    .foregroundStyle(Color(.inkSecondary))
                content
                    .padding(.top, 16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .padding(.bottom, Self.pageIndicatorClearance)
        }
    }
}

// MARK: - Page dots

/// Which page is on screen, as dots that show the current one clearly in Light and Dark.
/// Like the system's, a tap beside the middle goes back or on, and VoiceOver swipes up or down to change the page.
private struct PageDots: View {
    // MARK: - Constants

    private static let dotSize: CGFloat = 8
    private static let dotSpacing: CGFloat = 9
    private static let otherDotOpacity = 0.5
    private static let tapHeight: CGFloat = 28

    // MARK: - Properties

    @Binding var page: OnboardingViewModel.Page

    // MARK: - Body

    var body: some View {
        HStack(spacing: Self.dotSpacing) {
            ForEach(OnboardingViewModel.Page.allCases, id: \.self) { dotPage in
                Circle()
                    .fill(dotPage == page ? Color(.ink) : Color(.inkSecondary).opacity(Self.otherDotOpacity))
                    .frame(width: Self.dotSize, height: Self.dotSize)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Self.tapHeight)
        .overlay {
            HStack(spacing: 0) {
                tapArea(offset: -1)
                tapArea(offset: 1)
            }
        }
        .accessibilityElement(children: .ignore)
        // The value, not the label: VoiceOver speaks it again after each change.
        .accessibilityValue(Text("onboarding.page \(page.rawValue + 1) \(OnboardingViewModel.Page.allCases.count)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(by: 1)
            case .decrement: step(by: -1)
            @unknown default: break
            }
        }
    }

    // MARK: - Subviews

    private func tapArea(offset: Int) -> some View {
        Color.clear
            .contentShape(.rect)
            .onTapGesture { step(by: offset) }
    }

    // MARK: - Actions

    /// Moves `offset` pages; does nothing past the first or the last one.
    private func step(by offset: Int) {
        guard let newPage = OnboardingViewModel.Page(rawValue: page.rawValue + offset) else {
            return
        }
        page = newPage
    }
}

// MARK: - Wallets step

/// Lists wallets added during onboarding with a button to add more.
private struct WalletsStepContent: View {
    private static let iconSize: CGFloat = 28
    /// Starts the separator under the names, past the row's margin and chip.
    private static let separatorInset: CGFloat = 56

    let wallets: [Wallet]
    let onAddWallet: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !wallets.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(wallets.enumerated()), id: \.element.id) { index, wallet in
                        WalletBalanceRow(
                            walletBalance: WalletBalance(wallet: wallet, balance: wallet.openingBalance),
                            iconSize: Self.iconSize
                        )
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        if index < wallets.count - 1 {
                            Divider()
                                .overlay(Color(.hairline))
                                .padding(.leading, Self.separatorInset)
                        }
                    }
                }
                .background(Color(.surface), in: .rect(cornerRadius: SurfaceRadius.card, style: .continuous))
            }

            Button(action: onAddWallet) {
                Label("wallets.add", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }
}

// MARK: - Illustrations

/// A real-looking myBCA notification turning into a recorded Outflo row.
private struct HowItWorksIllustration: View {
    private static let samplePresetKey = "food"
    private static let sampleAmount: Decimal = 31_000
    /// The chip of a real transaction row.
    private static let iconSize: CGFloat = 40

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Stacked at accessibility text sizes, like a real transaction row.
    private var sampleRowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
    }

    private var sampleCategory: Domain.Category {
        if let food = CategoryPresets.presets(of: .expense).first(where: { $0.key == Self.samplePresetKey }) {
            return Domain.Category(
                name: food.name,
                origin: .preset,
                colorKey: food.colorKey,
                symbolName: food.symbolName,
                kind: food.kind,
                presetKey: food.key
            )
        }
        return Domain.Category(
            name: "Food & Drinks",
            origin: .preset,
            colorKey: .orange,
            symbolName: "fork.knife",
            kind: .expense,
            presetKey: Self.samplePresetKey
        )
    }

    var body: some View {
        let language = AppLanguage(locale: locale)
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Label("onboarding.sample.app", systemImage: "bell.fill")
                    .font(.footnote)
                    .foregroundStyle(Color(.inkSecondary))
                Text("onboarding.sample.title")
                    .font(.subheadline.bold())
                Text("onboarding.sample.body")
                    .font(.subheadline)
            }
            .foregroundStyle(Color(.ink))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.surface), in: .rect(cornerRadius: SurfaceRadius.card, style: .continuous))

            Image(systemName: "arrow.down")
                .font(.title3)
                .foregroundStyle(Color(.inkSecondary))
                .accessibilityHidden(true)

            sampleRowLayout {
                CategoryIcon(category: sampleCategory, size: Self.iconSize)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(CategoryDisplayName.name(for: sampleCategory, language: language))
                        .fontWeight(.semibold)
                    Text("onboarding.sample.recorded")
                        .font(.subheadline)
                        .foregroundStyle(Color(.inkSecondary))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: MoneyFormatter.plain(Self.sampleAmount, language: language))
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .lineLimit(1)
                    .layoutPriority(1)
                    .accessibilityLabel(Text(verbatim: MoneyFormatter.string(Self.sampleAmount, language: language)))
            }
            .foregroundStyle(Color(.ink))
            .padding()
            .background(Color(.surface), in: .rect(cornerRadius: SurfaceRadius.card, style: .continuous))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A preview of the four shortcut setup steps with a button that opens the setup sheet.
private struct AutomationSteps: View {
    let onOpenSetup: () -> Void

    var body: some View {
        let steps = ShortcutSetup.steps(for: ShortcutSetup.currentMode)

        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: ShortcutSetup.numberSymbol(forStepAt: index))
                            .accessibilityHidden(true)

                        Text(step.title)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(Color(.ink))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.surface), in: .rect(cornerRadius: SurfaceRadius.card, style: .continuous))

            Button(action: onOpenSetup) {
                Text("setup.title")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }
}

/// An app icon with a red review badge.
private struct BadgeIllustration: View {
    @ScaledMetric private var symbolSize: CGFloat = 72

    var body: some View {
        Image(systemName: "app.badge.fill")
            .symbolRenderingMode(.palette)
            .foregroundStyle(.red, Color(.ink))
            .font(.system(size: symbolSize))
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

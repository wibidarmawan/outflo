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
    // MARK: - Properties

    @Bindable var viewModel: OnboardingViewModel
    let makeAddWalletViewModel: () -> AddWalletViewModel
    @State private var isAddingWallet = false
    @State private var isShowingShortcutSetup = false
    @State private var isShowingFailure = false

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
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .background(Color(.systemGroupedBackground))
            .safeAreaInset(edge: .bottom) {
                primaryButton
                    .padding()
                    .background(Color(.systemGroupedBackground))
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("onboarding.skip") {
                        Task { await skip() }
                    }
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
                .frame(maxWidth: .infinity)
                // The fill is the label-color tint, so the title takes the background color to stay readable.
                .foregroundStyle(.background)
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
    private static var pageIndicatorClearance: CGFloat { 48 }

    let titleKey: LocalizedStringKey
    let bodyKey: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(titleKey)
                    .font(.largeTitle.bold())
                Text(bodyKey)
                    .foregroundStyle(.secondary)
                content
                    .padding(.top, 16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .padding(.bottom, Self.pageIndicatorClearance)
        }
    }
}

// MARK: - Wallets step

/// Lists wallets added during onboarding with a button to add more.
private struct WalletsStepContent: View {
    private static let cardCornerRadius: CGFloat = 20

    let wallets: [Wallet]
    let onAddWallet: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let language = AppLanguage(locale: locale)
        VStack(alignment: .leading, spacing: 16) {
            if !wallets.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(wallets.enumerated()), id: \.element.id) { index, wallet in
                        walletRow(wallet, language: language)
                        if index < wallets.count - 1 {
                            Divider()
                                .padding(.leading, 56)
                        }
                    }
                }
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Self.cardCornerRadius, style: .continuous))
            }

            Button(action: onAddWallet) {
                Label("wallets.add", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    private func walletRow(_ wallet: Wallet, language: AppLanguage) -> some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            WalletIcon(wallet: wallet)
                .accessibilityHidden(true)
            Text(verbatim: WalletDisplayName.name(for: wallet, language: language))
                .foregroundStyle(.primary)
            if !isStacked {
                Spacer(minLength: 8)
            }
            Text(verbatim: MoneyFormatter.signedString(wallet.openingBalance, language: language))
                .fontWeight(.medium)
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Illustrations

/// A real-looking myBCA notification turning into a recorded Outflo row.
private struct HowItWorksIllustration: View {
    private static let samplePresetKey = "food"
    private static let sampleAmount: Decimal = 31_000
    private static let cardCornerRadius: CGFloat = 20

    @Environment(\.locale) private var locale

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
                    .foregroundStyle(.secondary)
                Text("onboarding.sample.title")
                    .font(.subheadline.bold())
                Text("onboarding.sample.body")
                    .font(.subheadline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Self.cardCornerRadius, style: .continuous))

            Image(systemName: "arrow.down")
                .font(.title3)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            HStack(spacing: 12) {
                CategoryIcon(category: sampleCategory, size: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(CategoryDisplayName.name(for: sampleCategory, language: language))
                    Text("onboarding.sample.recorded")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(MoneyFormatter.string(Self.sampleAmount, language: language))
                    .fontWeight(.medium)
                    .monospacedDigit()
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Self.cardCornerRadius, style: .continuous))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A preview of the four shortcut setup steps with a button that opens the setup sheet.
private struct AutomationSteps: View {
    private static let cardCornerRadius: CGFloat = 20

    let onOpenSetup: () -> Void

    var body: some View {
        let steps = ShortcutSetup.steps(for: ShortcutSetup.currentMode)

        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: ShortcutSetup.numberSymbol(forStepAt: index))
                            .foregroundStyle(.primary)
                            .accessibilityHidden(true)

                        Text(step.title)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Self.cardCornerRadius, style: .continuous))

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
            .foregroundStyle(.red, .primary)
            .font(.system(size: symbolSize))
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

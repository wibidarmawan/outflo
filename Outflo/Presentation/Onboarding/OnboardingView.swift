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

    // MARK: - Body

    var body: some View {
        NavigationStack {
            TabView(selection: $viewModel.page) {
                OnboardingPage(titleKey: "onboarding.howItWorks.title", bodyKey: "onboarding.howItWorks.body") {
                    HowItWorksIllustration()
                }
                .tag(OnboardingViewModel.Page.howItWorks)

                OnboardingPage(titleKey: "onboarding.automation.title", bodyKey: "onboarding.automation.body") {
                    AutomationSteps()
                }
                .tag(OnboardingViewModel.Page.setUpAutomation)

                OnboardingPage(titleKey: "onboarding.badge.title", bodyKey: "onboarding.badge.body") {
                    BadgeIllustration()
                }
                .tag(OnboardingViewModel.Page.badgePermission)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .safeAreaInset(edge: .bottom) {
                primaryButton
                    .padding()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("onboarding.skip", action: viewModel.skip)
                }
            }
        }
        .interactiveDismissDisabled()
    }

    // MARK: - Subviews

    /// One button that stays put while pages slide; only its title and action follow the page.
    private var primaryButton: some View {
        Button(action: primaryAction) {
            Text(primaryTitleKey)
                .frame(maxWidth: .infinity)
                // The fill is the label-color tint, so the title takes the background color to stay readable.
                .foregroundStyle(.background)
                .contentTransition(.opacity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .animation(.default, value: viewModel.page)
    }

    private var primaryTitleKey: LocalizedStringKey {
        switch viewModel.page {
        case .howItWorks, .setUpAutomation: "onboarding.continue"
        case .badgePermission: "onboarding.badge.allow"
        }
    }

    // MARK: - Actions

    private func primaryAction() {
        guard viewModel.page != .badgePermission else {
            Task { await viewModel.requestBadgePermission() }
            return
        }
        withAnimation {
            viewModel.next()
        }
    }
}

// MARK: - Page

/// One onboarding page: a title, one short paragraph, and an illustration.
private struct OnboardingPage<Illustration: View>: View {
    /// Space under the content so the last line clears the page dots.
    private static var pageIndicatorClearance: CGFloat { 48 }

    let titleKey: LocalizedStringKey
    let bodyKey: LocalizedStringKey
    @ViewBuilder let illustration: Illustration

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(titleKey)
                    .font(.largeTitle.bold())
                Text(bodyKey)
                    .foregroundStyle(.secondary)
                illustration
                    .padding(.top, 16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .padding(.bottom, Self.pageIndicatorClearance)
        }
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
            .background(.background.secondary, in: .rect(cornerRadius: Self.cardCornerRadius, style: .continuous))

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
            .background(.background.secondary, in: .rect(cornerRadius: Self.cardCornerRadius, style: .continuous))
        }
        .accessibilityElement(children: .combine)
    }
}

/// The first five guide steps, numbered, with a button that opens Shortcuts.
private struct AutomationSteps: View {
    private static let onboardingStepCount = 5

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array(ShortcutGuide.steps.prefix(Self.onboardingStepCount).enumerated()), id: \.offset) { index, step in
                Label {
                    Text(step)
                } icon: {
                    Image(systemName: ShortcutGuide.numberSymbol(forStepAt: index))
                }
            }
            if let shortcutsURL = ShortcutGuide.shortcutsURL {
                Button {
                    openURL(shortcutsURL)
                } label: {
                    Label("guide.openShortcuts", systemImage: "arrow.up.forward.app")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .padding(.top, 8)
            }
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

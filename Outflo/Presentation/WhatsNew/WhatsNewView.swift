//
//  WhatsNewView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import SwiftUI

/// The one-time full-screen update flow: wallet balance setup, then category preset selection.
struct WhatsNewView: View {
    // MARK: - Constants

    private static let chipSize: CGFloat = 46

    // MARK: - Properties

    @Bindable var viewModel: WhatsNewViewModel
    @State private var isShowingFailure = false
    @FocusState private var isBalanceFocused: Bool
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("whatsNew.title")
                    .font(.largeTitle.bold())
                    .foregroundStyle(Color(.ink))

                stepContent
                    .id(viewModel.step)
                    .transition(.opacity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .background(Color(.ground))
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            continueButton
                .padding()
                .background(Color(.ground))
        }
        .interactiveDismissDisabled()
        .animation(reduceMotion ? .easeInOut : .snappy, value: viewModel.step)
        .alert("form.error.save", isPresented: $isShowingFailure) {
            Button("form.ok", role: .cancel) {}
        }
        .onAppear {
            if viewModel.step == .wallet {
                isBalanceFocused = true
            }
        }
        .onChange(of: viewModel.step) { _, newStep in
            isBalanceFocused = (newStep == .wallet)
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private var stepContent: some View {
        switch viewModel.step {
        case .wallet:
            Text("whatsNew.wallet.body")
                .foregroundStyle(Color(.inkSecondary))
            walletCard
                .padding(.top, 16)
        case .categories:
            Text("whatsNew.categories.body")
                .foregroundStyle(Color(.inkSecondary))
            CategoryPresetGrid(selection: $viewModel.selection)
                .padding(.top, 8)
                .disabled(viewModel.isFinishing)
        case nil:
            EmptyView()
        }
    }

    /// The BCA chip and name over the balance field, on the onboarding card surface.
    private var walletCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                WalletIcon(colorKey: WalletPresets.bca.colorKey, symbolName: WalletPresets.bca.symbolName, size: Self.chipSize)
                Text(verbatim: WalletDisplayName.name(forPreset: WalletPresets.bca, language: AppLanguage(locale: locale)))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color(.ink))
            }
            Divider()
                .overlay(Color(.hairline))
            VStack(alignment: .leading, spacing: 4) {
                Text("wallet.balance.current")
                    .font(.subheadline)
                    .foregroundStyle(Color(.inkSecondary))
                    .accessibilityHidden(true)
                HStack(spacing: 4) {
                    Text(verbatim: "Rp")
                        .foregroundStyle(Color(.inkSecondary))
                        .accessibilityHidden(true)
                    TextField("form.amount.placeholder", text: $viewModel.balanceText)
                        .keyboardType(.decimalPad)
                        .focused($isBalanceFocused)
                        .accessibilityLabel(Text("wallet.balance.current"))
                        .foregroundStyle(Color(.ink))
                }
                .font(.title2.weight(.semibold))
                .monospacedDigit()
            }
        }
        .padding()
        .background(Color(.surface), in: .rect(cornerRadius: SurfaceRadius.card, style: .continuous))
        .disabled(viewModel.isFinishing)
    }

    /// The one primary action, pinned above the keyboard and the home indicator.
    private var continueButton: some View {
        Button {
            Task { await finishCurrentStep() }
        } label: {
            Text("whatsNew.continue")
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                // On the accent fill the title takes the background color; a disabled button has no such fill.
                .foregroundStyle(isContinueDisabled ? Color(.inkSecondary) : Color(.ground))
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(isContinueDisabled)
    }

    private var isContinueDisabled: Bool {
        if viewModel.isFinishing {
            return true
        }
        return viewModel.step == .wallet && !viewModel.canContinue
    }

    // MARK: - Actions

    /// Runs the active step; on success the flow advances or RootView closes the cover, on failure the alert shows.
    private func finishCurrentStep() async {
        do {
            switch viewModel.step {
            case .wallet:
                try await viewModel.finishWallet()
            case .categories:
                try await viewModel.finishCategories()
            case nil:
                break
            }
        } catch {
            isShowingFailure = true
        }
    }
}

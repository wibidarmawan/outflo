//
//  WhatsNewView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import SwiftUI

/// The one-time full-screen wallet step: what changed, the BCA wallet, its current balance, and Continue.
struct WhatsNewView: View {
    // MARK: - Constants

    private static let chipSize: CGFloat = 44
    private static let cardCornerRadius: CGFloat = 20

    // MARK: - Properties

    @Bindable var viewModel: WhatsNewViewModel
    @State private var isShowingFailure = false
    @FocusState private var isBalanceFocused: Bool
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("whatsNew.title")
                    .font(.largeTitle.bold())
                Text("whatsNew.wallet.body")
                    .foregroundStyle(.secondary)
                walletCard
                    .padding(.top, 16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            continueButton
                .padding()
        }
        .interactiveDismissDisabled()
        .alert("form.error.save", isPresented: $isShowingFailure) {
            Button("form.ok", role: .cancel) {}
        }
        .onAppear {
            isBalanceFocused = true
        }
    }

    // MARK: - Subviews

    /// The BCA chip and name over the balance field, on the onboarding card surface.
    private var walletCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                WalletIcon(colorKey: WalletPresets.bca.colorKey, symbolName: WalletPresets.bca.symbolName, size: Self.chipSize)
                Text(verbatim: WalletDisplayName.name(forPreset: WalletPresets.bca, language: AppLanguage(locale: locale)))
                    .font(.title3.weight(.semibold))
            }
            Divider()
            VStack(alignment: .leading, spacing: 4) {
                Text("wallet.balance.current")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                HStack(spacing: 4) {
                    Text(verbatim: "Rp")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    TextField("form.amount.placeholder", text: $viewModel.balanceText)
                        .keyboardType(.decimalPad)
                        .focused($isBalanceFocused)
                        .accessibilityLabel(Text("wallet.balance.current"))
                }
                .font(.title2.weight(.semibold))
                .monospacedDigit()
            }
        }
        .padding()
        .background(.background.secondary, in: .rect(cornerRadius: Self.cardCornerRadius, style: .continuous))
        .disabled(viewModel.isFinishing)
    }

    /// The one primary action, pinned above the keyboard and the home indicator.
    private var continueButton: some View {
        Button {
            Task { await finish() }
        } label: {
            Text("whatsNew.continue")
                .frame(maxWidth: .infinity)
                // The fill is the label-color tint, so the title takes the background color to stay readable.
                .foregroundStyle(.background)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(!viewModel.canContinue || viewModel.isFinishing)
    }

    // MARK: - Actions

    /// Runs the step; on success RootView closes the cover, on failure the alert shows and the step stays.
    private func finish() async {
        do {
            try await viewModel.finish()
        } catch {
            isShowingFailure = true
        }
    }
}

//
//  MoneyReceivedView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// Records money that came back and shows what is still owed. Pushed from the form, or shown alone by `MoneyReceivedSheet`.
struct MoneyReceivedView: View {
    // MARK: - Properties

    @State private var viewModel: MoneyReceivedViewModel
    @State private var hasFailed = false
    @FocusState private var isAmountFocused: Bool
    /// Called by Cancel; nil shows no Cancel, for a pushed screen that has a back button.
    private let onCancel: (() -> Void)?
    /// Called once the receipt is stored.
    private let onSaved: () -> Void
    @Environment(\.locale) private var locale

    /// Creates the receipt screen.
    init(viewModel: MoneyReceivedViewModel, onCancel: (() -> Void)? = nil, onSaved: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onCancel = onCancel
        self.onSaved = onSaved
    }

    // MARK: - Body

    var body: some View {
        Form {
            amountSection
            resultSection
                .surfaceRows()
        }
        .groundBackground()
        .navigationTitle(Text("owed.markReceived"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .alert("form.error.save", isPresented: $hasFailed) {
            Button("form.ok", role: .cancel) {}
        }
        .disabled(viewModel.isSaving)
        .task {
            isAmountFocused = true
        }
    }

    // MARK: - Sections

    private var amountSection: some View {
        Section {
            AmountField(text: $viewModel.amountText, isFocused: $isAmountFocused, labelKey: "owed.received.amount")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        } header: {
            Text("owed.received.amount")
                .foregroundStyle(Color(.inkSecondary))
        } footer: {
            Text(verbatim: viewModel.moneyOwed.name)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(.ink))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    /// What is still owed follows the typed amount without motion; the date never changes.
    private var resultSection: some View {
        Section {
            LabeledContent {
                remainingValue
            } label: {
                rowTitle("owed.remaining")
            }
            if viewModel.result?.isSettled != true {
                LabeledContent {
                    valueText(dueText)
                } label: {
                    rowTitle("owed.dueDate")
                }
            }
        }
    }

    @ViewBuilder
    private var remainingValue: some View {
        if viewModel.exceedsRemaining {
            NeedsCheckLabel("owed.received.tooMuch")
                .labelStyle(CompactLabelStyle())
                .fontWeight(.semibold)
                .foregroundStyle(Color(.attention))
        } else if viewModel.result?.isSettled == true {
            valueText(Text("debt.paidOff"))
        } else {
            valueText(Text(verbatim: MoneyFormatter.string(shownItem.remainingAmount, language: language)))
                .monospacedDigit()
        }
    }

    // MARK: - Row pieces

    private func rowTitle(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .foregroundStyle(Color(.inkSecondary))
    }

    private func valueText(_ text: Text) -> some View {
        text
            .fontWeight(.semibold)
            .foregroundStyle(Color(.ink))
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if let onCancel {
            ToolbarItem(placement: .cancellationAction) {
                Button("form.cancel", role: .cancel) {
                    onCancel()
                }
                .tint(Color(.ink))
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            SheetPrimaryButton(titleKey: "form.save", isEnabled: viewModel.canSave) {
                Task { await save() }
            }
        }
    }

    // MARK: - Actions

    private func save() async {
        do {
            if try await viewModel.save() {
                onSaved()
            }
        } catch {
            hasFailed = true
        }
    }

    // MARK: - Text

    /// The item after the receipt, or as it is while the amount is not valid.
    private var shownItem: MoneyOwed {
        viewModel.result ?? viewModel.moneyOwed
    }

    private var dueText: Text {
        guard let dueDate = viewModel.moneyOwed.dueDate else {
            return Text("owed.noDate")
        }
        return Text(verbatim: DueDateText.date(dueDate, calendar: viewModel.calendar, language: language))
    }

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }
}

/// The receipt as its own half-height sheet, opened by a swipe.
struct MoneyReceivedSheet: View {
    // MARK: - Properties

    let viewModel: MoneyReceivedViewModel
    @Environment(\.dismiss) private var dismiss

    // MARK: - Body

    var body: some View {
        NavigationStack {
            MoneyReceivedView(viewModel: viewModel, onCancel: { dismiss() }, onSaved: { dismiss() })
        }
        .presentationDetents([.medium])
    }
}

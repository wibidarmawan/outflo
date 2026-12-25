//
//  DebtPaymentView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

/// Records one payment on a debt and shows what it leaves. Pushed from the form, or shown alone by `DebtPaymentSheet`.
struct DebtPaymentView: View {
    // MARK: - Properties

    @State private var viewModel: DebtPaymentViewModel
    @State private var hasFailed = false
    @FocusState private var isAmountFocused: Bool
    /// Called by Cancel; nil shows no Cancel, for a pushed screen that has a back button.
    private let onCancel: (() -> Void)?
    /// Called once the payment is stored.
    private let onSaved: () -> Void
    @Environment(\.locale) private var locale

    /// Creates the payment screen.
    init(viewModel: DebtPaymentViewModel, onCancel: (() -> Void)? = nil, onSaved: @escaping () -> Void) {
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
        .navigationTitle(Text("debt.markPaid"))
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
            AmountField(text: $viewModel.amountText, isFocused: $isAmountFocused, labelKey: "debt.payment.amount")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        } header: {
            Text("debt.payment.amount")
                .foregroundStyle(Color(.inkSecondary))
        } footer: {
            Text(verbatim: viewModel.debt.name)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(.ink))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    /// What is left and when it is due; both follow the typed amount without motion. A monthly debt also asks when it was paid.
    private var resultSection: some View {
        Section {
            LabeledContent {
                remainingValue
            } label: {
                rowTitle("debt.remaining")
            }
            if viewModel.result?.isPaidOff != true {
                LabeledContent {
                    valueText(Text(verbatim: dueText))
                } label: {
                    rowTitle(movesDueDate ? "debt.nextDueDate" : "debt.dueDate")
                }
            }
            if viewModel.recordsHistory {
                DatePicker(selection: $viewModel.paidAt, in: ...viewModel.latestPaidAt, displayedComponents: .date) {
                    rowTitle("debt.payment.date")
                }
            }
        }
    }

    @ViewBuilder
    private var remainingValue: some View {
        if viewModel.exceedsRemaining {
            NeedsCheckLabel("debt.payment.tooMuch")
                .labelStyle(CompactLabelStyle())
                .fontWeight(.semibold)
                .foregroundStyle(Color(.attention))
        } else if viewModel.result?.isPaidOff == true {
            valueText(Text("debt.paidOff"))
        } else {
            valueText(Text(verbatim: MoneyFormatter.string(shownDebt.remainingAmount, language: language)))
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

    /// The debt after the payment, or as it is while the amount is not valid.
    private var shownDebt: Debt {
        viewModel.result ?? viewModel.debt
    }

    private var movesDueDate: Bool {
        shownDebt.dueDate != viewModel.debt.dueDate
    }

    private var dueText: String {
        DebtDueText.date(shownDebt.dueDate, calendar: viewModel.calendar, language: language)
    }

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }
}

/// The payment as its own half-height sheet, opened by a swipe.
struct DebtPaymentSheet: View {
    // MARK: - Properties

    let viewModel: DebtPaymentViewModel
    @Environment(\.dismiss) private var dismiss

    // MARK: - Body

    var body: some View {
        NavigationStack {
            DebtPaymentView(viewModel: viewModel, onCancel: { dismiss() }, onSaved: { dismiss() })
        }
        .presentationDetents([.medium])
    }
}

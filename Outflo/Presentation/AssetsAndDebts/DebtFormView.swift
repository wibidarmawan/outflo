//
//  DebtFormView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

/// The sheet that adds or edits one debt; an existing debt can also be paid, get its last payment undone, or be deleted here.
struct DebtFormView: View {
    // MARK: - Constants

    /// Between a field's caption and its content.
    private static let captionSpacing: CGFloat = 4
    /// With the button's own padding, this makes it at least 44pt high.
    private static let buttonLabelMinHeight: CGFloat = 32

    // MARK: - Properties

    @State private var viewModel: DebtFormViewModel
    /// The payment screen's ViewModel, made when the owner opens it.
    @State private var paymentViewModel: DebtPaymentViewModel?
    @State private var isRecordingPayment = false
    @State private var isConfirmingUndo = false
    @State private var isConfirmingDeletion = false
    @State private var hasFailed = false
    /// The caret in the installment, so grouping can keep it between the same digits.
    @State private var installmentSelection: TextSelection?
    @FocusState private var isAmountFocused: Bool
    @FocusState private var isNameFocused: Bool
    @FocusState private var isInstallmentFocused: Bool
    private let makePaymentViewModel: @MainActor (Debt) -> DebtPaymentViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the sheet.
    /// - Parameter makePaymentViewModel: builds the ViewModel of the payment screen Mark as Paid opens.
    init(viewModel: DebtFormViewModel, makePaymentViewModel: @escaping @MainActor (Debt) -> DebtPaymentViewModel) {
        _viewModel = State(initialValue: viewModel)
        self.makePaymentViewModel = makePaymentViewModel
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                detailsSection
                    .surfaceRows()
                if let debt = viewModel.debt {
                    if !debt.isPaidOff {
                        paymentSection(debt)
                    }
                    if viewModel.showsHistory {
                        DebtHistorySection(viewModel: viewModel, onUndo: { isConfirmingUndo = true })
                    }
                    deleteSection
                        .surfaceRows()
                }
            }
            .groundBackground()
            .navigationTitle(viewModel.debt == nil ? Text("debt.title.add") : Text("debt.title.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .navigationDestination(isPresented: $isRecordingPayment) {
                if let paymentViewModel {
                    // Closes the whole sheet, not only the pushed screen.
                    DebtPaymentView(viewModel: paymentViewModel, onSaved: { dismiss() })
                }
            }
            .alert(undoTitle, isPresented: $isConfirmingUndo) {
                Button("debt.undo.confirm", role: .destructive) {
                    Task { await undoLastPayment() }
                }
                Button("debt.undo.keep", role: .cancel) {}
            } message: {
                undoMessage
            }
            .alert(deletionTitle, isPresented: $isConfirmingDeletion) {
                Button("review.delete", role: .destructive) {
                    Task { await delete() }
                }
                Button("form.cancel", role: .cancel) {}
            } message: {
                Text("debt.delete.message")
            }
            .alert("form.error.save", isPresented: $hasFailed) {
                Button("form.ok", role: .cancel) {}
            }
            .disabled(viewModel.isSaving)
        }
        .task {
            isAmountFocused = viewModel.debt == nil
        }
    }

    // MARK: - Sections

    /// The amount stands on the ground, without a card.
    private var amountSection: some View {
        Section {
            AmountField(text: $viewModel.amountText, isFocused: $isAmountFocused, labelKey: "debt.remaining")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        } header: {
            Text("debt.remaining")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    private var detailsSection: some View {
        Section {
            captioned("debt.name", focus: $isNameFocused) {
                TextField(text: $viewModel.name, prompt: Text("debt.name.placeholder")) {
                    Text("debt.name")
                }
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
            }
            DatePicker(selection: $viewModel.dueDate, displayedComponents: .date) {
                Text("debt.dueDate")
                    .foregroundStyle(Color(.inkSecondary))
            }
            repeatRow
            if viewModel.repeatsMonthly {
                installmentRow
            }
        } footer: {
            Text("debt.footer")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    private var repeatRow: some View {
        VStack(alignment: .leading, spacing: Self.captionSpacing) {
            caption("debt.repeat")
            Picker(selection: repeatsMonthlyBinding) {
                Text("debt.repeat.once").tag(false)
                Text("debt.repeat.monthly").tag(true)
            } label: {
                Text("debt.repeat")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private var installmentRow: some View {
        captioned("debt.installment", focus: $isInstallmentFocused) {
            TextField(
                text: $viewModel.installmentText,
                selection: $installmentSelection,
                prompt: Text("debt.installment.placeholder")
            ) {
                Text("debt.installment")
            }
            .keyboardType(.decimalPad)
            .monospacedDigit()
            .groupsAmount(text: $viewModel.installmentText, selection: $installmentSelection)
        }
    }

    private func paymentSection(_ debt: Debt) -> some View {
        Section {
            Button {
                paymentViewModel = makePaymentViewModel(debt)
                isRecordingPayment = true
            } label: {
                Text("debt.markPaid")
                    .fontWeight(.semibold)
                    // On the accent fill the title takes the background color; a disabled button has no such fill.
                    .foregroundStyle(viewModel.canRecordPayment ? Color(.ground) : Color(.inkSecondary))
                    .frame(maxWidth: .infinity, minHeight: Self.buttonLabelMinHeight)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .disabled(!viewModel.canRecordPayment)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    private var deleteSection: some View {
        Section {
            Button("debt.delete", role: .destructive) {
                isConfirmingDeletion = true
            }
        }
    }

    // MARK: - Row pieces

    /// A text field under its caption; a tap on the caption starts typing too.
    private func captioned(
        _ key: LocalizedStringKey,
        focus: FocusState<Bool>.Binding,
        @ViewBuilder field: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: Self.captionSpacing) {
            caption(key)
            field()
                .focused(focus)
                .fontWeight(.semibold)
                .foregroundStyle(Color(.ink))
        }
        .contentShape(.rect)
        .onTapGesture { focus.wrappedValue = true }
    }

    /// VoiceOver reads the control's own title instead.
    private func caption(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.subheadline)
            .foregroundStyle(Color(.inkSecondary))
            .accessibilityHidden(true)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("form.cancel", role: .cancel) {
                dismiss()
            }
            .tint(Color(.ink))
        }
        ToolbarItem(placement: .confirmationAction) {
            SheetPrimaryButton(titleKey: viewModel.debt == nil ? "form.add" : "form.save", isEnabled: viewModel.canSave) {
                Task { await save() }
            }
        }
    }

    // MARK: - Actions

    private func save() async {
        do {
            if try await viewModel.save() {
                dismiss()
            }
        } catch {
            hasFailed = true
        }
    }

    /// The history stays as it is while the sheet closes; the list shows the change after that.
    private func undoLastPayment() async {
        do {
            if try await viewModel.undoLastPayment() {
                dismiss()
            }
        } catch {
            hasFailed = true
        }
    }

    private func delete() async {
        do {
            try await viewModel.delete()
            dismiss()
        } catch {
            hasFailed = true
        }
    }

    // MARK: - Text

    private var undoTitle: Text {
        Text("debt.undo.title \(MoneyFormatter.string(viewModel.payments.first?.amount ?? 0, language: language))")
    }

    /// What undoing leaves; it names the due date only when that moves back.
    @ViewBuilder
    private var undoMessage: some View {
        if let debt = viewModel.debt, let result = viewModel.undoResult {
            let remaining = MoneyFormatter.string(result.remainingAmount, language: language)
            if result.dueDate == debt.dueDate {
                Text("debt.undo.message \(remaining)")
            } else {
                Text("debt.undo.message \(remaining) \(DebtDueText.date(result.dueDate, calendar: viewModel.calendar, language: language))")
            }
        }
    }

    private var language: AppLanguage {
        AppLanguage(locale: locale)
    }

    private var deletionTitle: Text {
        Text("form.category.delete.title \(viewModel.debt?.name ?? "")")
    }

    // MARK: - Bindings

    /// Opens and closes the installment row with the tab's own motion.
    private var repeatsMonthlyBinding: Binding<Bool> {
        Binding(
            get: { viewModel.repeatsMonthly },
            set: { repeatsMonthly in
                withAnimation(AssetsAndDebtsMotion.listChange(reduceMotion: reduceMotion)) {
                    viewModel.repeatsMonthly = repeatsMonthly
                }
            }
        )
    }
}

//
//  TransactionFormView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import SwiftUI

/// The sheet that adds, edits or reviews one transaction: kind, amount, category or wallets, date, note.
/// A scanned receipt adds its image, its store and an offer to merge it with a matching notification.
struct TransactionFormView: View {
    // MARK: - Constants

    /// The note field grows to three lines, then scrolls.
    private static let noteLineLimit = 1...3
    /// The store name wraps, so all of it can be checked against the receipt.
    private static let storeLineLimit = 1...3
    /// Between a field's caption and its text.
    private static let captionSpacing: CGFloat = 4
    /// Lets the title shrink at large text sizes instead of being cut between the two buttons.
    private static let titleMinimumScale: CGFloat = 0.5

    // MARK: - Properties

    @State private var viewModel: TransactionFormViewModel
    @State private var isSaving = false
    @State private var errorMessageKey: LocalizedStringKey?
    @State private var shouldDismissAfterError = false
    @State private var isShowingRulePrompt = false
    @State private var isShowingApplyPrompt = false
    @State private var isShowingRefusal = false
    @FocusState private var isAmountFocused: Bool
    @FocusState private var isStoreFocused: Bool
    @FocusState private var isNoteFocused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Creates the sheet.
    init(viewModel: TransactionFormViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    receiptImageSection
                    receiptMatchSection
                        .surfaceRows()
                    kindSection
                    amountSection
                    Group {
                        rawTextSection
                        detailsSection
                        storeSection
                        noteSection
                    }
                    .surfaceRows()
                }
                .groundBackground()
                .onChange(of: viewModel.receiptMatch?.id) { _, matchID in
                    guard let matchID else { return }
                    withAnimation(reduceMotion ? nil : .default) {
                        proxy.scrollTo(matchID)
                    }
                }
            }
            .navigationTitle(titleKey)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert(errorMessageKey ?? "form.error.save", isPresented: isShowingError) {
                Button("form.ok", role: .cancel) {
                    if shouldDismissAfterError {
                        shouldDismissAfterError = false
                        dismiss()
                    }
                }
            }
            .moneyOwedRefusalAlert(isPresented: $isShowingRefusal)
            .alert(rulePromptTitle, isPresented: $isShowingRulePrompt) {
                Button("rule.prompt.always") {
                    Task { await rememberRule() }
                }
                Button("rule.prompt.once", role: .cancel) {
                    dismiss()
                }
            }
            .alert("rule.apply.title \(viewModel.pendingMatchCount)", isPresented: $isShowingApplyPrompt) {
                Button("rule.apply.confirm") {
                    Task { await applyRuleToPending() }
                }
                Button("rule.apply.skip", role: .cancel) {
                    dismiss()
                }
            }
            .disabled(isSaving)
        }
        .task {
            await viewModel.load()
            isAmountFocused = viewModel.mode == .add || viewModel.amount == nil
        }
        .task(id: viewModel.receiptMatchKey) {
            await viewModel.refreshReceiptMatch()
        }
    }

    // MARK: - Receipt sections

    @ViewBuilder
    private var receiptImageSection: some View {
        if let draft = viewModel.receiptDraft {
            Section {
                ReceiptThumbnail(imageData: draft.imageData)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } footer: {
                Text("form.scan.check")
                    .foregroundStyle(Color(.inkSecondary))
            }
        }
    }

    /// The question that has to be answered before a scanned payment can be added.
    @ViewBuilder
    private var receiptMatchSection: some View {
        if let match = viewModel.receiptMatch {
            Section {
                ReceiptMatchCard(
                    match: match,
                    wallet: viewModel.receiptMatchWallet,
                    isTransfer: viewModel.kind == .transfer,
                    canMerge: viewModel.canMergeReceipt,
                    mergesIntoSameWallet: viewModel.mergesIntoSameWallet,
                    onMerge: { Task { await mergeReceipt() } },
                    onKeepSeparate: { viewModel.keepSeparate() }
                )
                .id(match.id)
            }
        }
    }

    @ViewBuilder
    private var storeSection: some View {
        if viewModel.receiptDraft != nil, viewModel.kind != .transfer {
            Section {
                captioned("form.store", focus: $isStoreFocused) {
                    TextField("form.store", text: $viewModel.store, axis: .vertical)
                        .lineLimit(Self.storeLineLimit)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                }
            }
        }
    }

    // MARK: - Sections

    /// Expense / Income / Transfer above the grouped sections; no segment is selected while the kind is unknown.
    private var kindSection: some View {
        Section {
            Picker(selection: $viewModel.kind) {
                Text("form.kind.expense").tag(Optional(TransactionFormViewModel.FormKind.expense))
                Text("form.kind.income").tag(Optional(TransactionFormViewModel.FormKind.income))
                Text("form.kind.transfer").tag(Optional(TransactionFormViewModel.FormKind.transfer))
            } label: {
                EmptyView()
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    /// The amount stands on the ground, without a card.
    private var amountSection: some View {
        Section {
            AmountField(text: $viewModel.amountText, isFocused: $isAmountFocused)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
    }

    /// The notification text, so the owner can read what an unrecognized notification said.
    @ViewBuilder
    private var rawTextSection: some View {
        if let transaction = viewModel.existingTransaction, transaction.parseResult == .unrecognized, let rawText = transaction.rawText {
            Section {
                Text(verbatim: rawText)
                    .font(.callout)
                    .foregroundStyle(Color(.inkSecondary))
                    .textSelection(.enabled)
            } header: {
                NeedsCheckLabel()
                    .foregroundStyle(Color(.inkSecondary))
            }
        }
    }

    /// Category and wallet for an expense or income, From and To for a transfer, neither until a kind is chosen.
    /// The date is always there.
    private var detailsSection: some View {
        Section {
            switch viewModel.kind {
            case .expense, .income:
                categoryRow
                walletRow(titleKey: "form.wallet", selection: $viewModel.wallet, offersNoWallet: true)
            case .transfer:
                walletRow(titleKey: "form.wallet.from", selection: $viewModel.wallet, offersNoWallet: false, side: .from)
                walletRow(titleKey: "form.wallet.to", selection: $viewModel.destinationWallet, offersNoWallet: false, side: .to)
            case nil:
                EmptyView()
            }
            dateRow
        } footer: {
            if viewModel.exceededMoneyOwed != nil || !viewModel.walletsOpenedLater.isEmpty {
                VStack(alignment: .leading, spacing: Self.captionSpacing) {
                    if let item = viewModel.exceededMoneyOwed {
                        exceededLabel(item)
                    }
                    ForEach(viewModel.walletsOpenedLater) { wallet in
                        beforeOpeningText(wallet)
                            .foregroundStyle(Color(.inkSecondary))
                    }
                }
            }
        }
    }

    /// Why a repayment larger than what is owed can't be saved.
    private func exceededLabel(_ item: MoneyOwed) -> some View {
        let remaining = MoneyFormatter.string(item.remainingAmount, language: AppLanguage(locale: locale))
        return NeedsCheckLabel("form.error.exceedsOwed \(item.name) \(remaining)")
            .labelStyle(CompactLabelStyle())
            .fontWeight(.semibold)
            .foregroundStyle(Color(.attention))
    }

    /// Says why the wallet's balance won't change, and from when it would.
    private func beforeOpeningText(_ wallet: Wallet) -> Text {
        let name = WalletDisplayName.name(for: wallet, language: AppLanguage(locale: locale))
        return Text("form.beforeOpening \(name) \(WalletStartDate.string(wallet, locale: locale))")
    }

    private var categoryRow: some View {
        NavigationLink {
            CategoryPickerView(viewModel: viewModel)
        } label: {
            LabeledContent {
                if let category = viewModel.category {
                    HStack(spacing: 8) {
                        CategoryIcon(category: category)
                            .accessibilityHidden(true)
                        valueText(Text(CategoryDisplayName.name(for: category, language: AppLanguage(locale: locale))))
                    }
                } else {
                    Text("form.category.none")
                        .foregroundStyle(Color(.inkSecondary))
                }
            } label: {
                rowTitle("form.category")
            }
        }
    }

    /// A row that pushes the wallet picker; an empty transfer side shows no value until one is chosen.
    /// - Parameter side: the transfer side, which may name a person; nil for an expense or income.
    private func walletRow(
        titleKey: LocalizedStringKey,
        selection: Binding<Wallet?>,
        offersNoWallet: Bool,
        side: TransactionFormViewModel.TransferSide? = nil
    ) -> some View {
        NavigationLink {
            WalletPickerView(
                titleKey: titleKey,
                wallets: viewModel.wallets,
                offersNoWallet: offersNoWallet,
                selection: selection,
                people: side.flatMap { people(for: $0) }
            )
        } label: {
            LabeledContent {
                if let choice = viewModel.partyChoice, choice.side == side {
                    valueText(Text(verbatim: choice.name))
                } else if let wallet = selection.wrappedValue {
                    valueText(Text(WalletDisplayName.name(for: wallet, language: AppLanguage(locale: locale))))
                } else if offersNoWallet {
                    Text("wallet.none")
                        .foregroundStyle(Color(.inkSecondary))
                }
            } label: {
                rowTitle(titleKey)
            }
        }
    }

    private func people(for side: TransactionFormViewModel.TransferSide) -> WalletPickerView.People? {
        guard viewModel.offersPeople else {
            return nil
        }
        let choice = viewModel.partyChoice.flatMap { $0.side == side ? $0 : nil }
        return WalletPickerView.People(
            items: viewModel.parties(for: side),
            selected: choice?.party,
            offersNew: side == .to,
            choose: { viewModel.choose($0, name: $1, side: side) }
        )
    }

    private var dateRow: some View {
        DatePicker(selection: $viewModel.date) {
            rowTitle("form.date")
        }
    }

    private var noteSection: some View {
        Section {
            captioned("form.note", focus: $isNoteFocused) {
                TextField("form.note.placeholder", text: $viewModel.note, axis: .vertical)
                    .lineLimit(Self.noteLineLimit)
                    .textInputAutocapitalization(.sentences)
            }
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

    /// A text field under its caption; VoiceOver reads the field's own title instead of the caption.
    /// A tap on the caption starts typing too.
    private func captioned(
        _ key: LocalizedStringKey,
        focus: FocusState<Bool>.Binding,
        @ViewBuilder field: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: Self.captionSpacing) {
            Text(key)
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
                .accessibilityHidden(true)
            field()
                .focused(focus)
                .foregroundStyle(Color(.ink))
        }
        .contentShape(.rect)
        .onTapGesture { focus.wrappedValue = true }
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
        ToolbarItem(placement: .principal) {
            Text(titleKey)
                .font(.headline)
                .foregroundStyle(Color(.ink))
                .lineLimit(1)
                .minimumScaleFactor(Self.titleMinimumScale)
                .accessibilityAddTraits(.isHeader)
        }
        ToolbarItem(placement: .confirmationAction) {
            Button {
                Task { await submit() }
            } label: {
                Text(primaryKey)
                    .fontWeight(.semibold)
                    // On the accent fill the title takes the background color; a disabled button has no such fill.
                    .foregroundStyle(canSubmit ? Color(.ground) : Color(.inkSecondary))
            }
            .buttonStyle(.glassProminent)
            .disabled(!canSubmit)
        }
    }

    private var canSubmit: Bool {
        viewModel.canSave && !isSaving
    }

    // MARK: - Actions

    private func submit() async {
        isSaving = true
        defer { isSaving = false }
        do {
            switch viewModel.mode {
            case .review, .reviewAsTransfer:
                try await viewModel.confirm()
            case .add, .addTransfer, .scan, .edit:
                try await viewModel.save()
            }
            finish()
        } catch ReceiptFormError.matchFound {
            // The match card is now in the form and asks the question.
            return
        } catch DomainError.sameWallet {
            errorMessageKey = "form.error.sameWallet"
        } catch DomainError.exceedsMoneyOwed {
            // The button is off for a counted excess, so a repayment that isn't counted yet covers the rest.
            errorMessageKey = "form.error.exceedsPending"
        } catch DomainError.moneyOwedBelowZero {
            isShowingRefusal = true
        } catch {
            errorMessageKey = "form.error.save"
        }
    }

    private func mergeReceipt() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await viewModel.mergeReceipt()
            finish()
        } catch DomainError.notFound {
            errorMessageKey = "form.error.receiptChanged"
            await viewModel.refreshReceiptMatch()
        } catch DomainError.sameWallet {
            errorMessageKey = "form.error.sameWallet"
        } catch {
            errorMessageKey = "form.error.save"
        }
    }

    /// Asks whether to remember the category when there is a rule to offer, else closes the sheet.
    private func finish() {
        if viewModel.ruleSuggestion != nil {
            isShowingRulePrompt = true
        } else {
            dismiss()
        }
    }

    private func rememberRule() async {
        do {
            try await viewModel.rememberSuggestedRule()
            if viewModel.pendingMatchCount > 0 {
                isShowingApplyPrompt = true
            } else {
                dismiss()
            }
        } catch {
            shouldDismissAfterError = true
            errorMessageKey = "form.error.save"
        }
    }

    private func applyRuleToPending() async {
        do {
            try await viewModel.applySuggestedRuleToPending()
            dismiss()
        } catch {
            shouldDismissAfterError = true
            errorMessageKey = "form.error.save"
        }
    }

    // MARK: - Text

    private var rulePromptTitle: Text {
        guard let suggestion = viewModel.ruleSuggestion else {
            return Text(verbatim: "")
        }
        let categoryName = CategoryDisplayName.name(for: viewModel.ruleSuggestionCategory, language: AppLanguage(locale: locale))
        return Text("rule.prompt.title \(suggestion.label) \(categoryName)")
    }

    private var titleKey: LocalizedStringKey {
        switch viewModel.mode {
        case .add, .addTransfer: "form.title.add"
        case .scan: "form.title.scan"
        case .edit: "form.title.edit"
        case .review, .reviewAsTransfer: "form.title.review"
        }
    }

    private var primaryKey: LocalizedStringKey {
        switch viewModel.mode {
        case .add, .addTransfer, .scan: "form.add"
        case .edit: "form.save"
        case .review, .reviewAsTransfer: "form.confirm"
        }
    }

    // MARK: - Bindings

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { errorMessageKey != nil },
            set: { isShowing in
                if !isShowing {
                    errorMessageKey = nil
                }
            }
        )
    }
}

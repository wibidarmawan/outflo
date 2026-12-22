//
//  WalletDetailView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import SwiftUI

/// One wallet: its balance, Adjust Balance, its name, notification source apps, history by day, and Delete.
struct WalletDetailView: View {
    // MARK: - Properties

    @State private var viewModel: WalletDetailViewModel
    @State private var formViewModel: TransactionFormViewModel?
    @State private var name = ""
    @State private var newSourceApp = ""
    @State private var isAdjusting = false
    @State private var isConfirmingDeletion = false
    @State private var failureKey: LocalizedStringKey?
    @FocusState private var isNameFocused: Bool
    private let makeFormViewModel: @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase

    /// Creates the wallet screen.
    /// - Parameter makeFormViewModel: builds the ViewModel of the edit sheet a history row opens.
    init(
        viewModel: WalletDetailViewModel,
        makeFormViewModel: @escaping @MainActor (TransactionFormViewModel.Mode) -> TransactionFormViewModel
    ) {
        _viewModel = State(initialValue: viewModel)
        self.makeFormViewModel = makeFormViewModel
    }

    // MARK: - Body

    var body: some View {
        List {
            if let balance = viewModel.balance {
                Section {
                    BalanceHeader(amount: balance.balance, captionKey: "wallet.balance.current")
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                Group {
                    manageSection
                    sourceAppsSection(for: balance.wallet)
                    historySections
                    deleteSection
                }
                .surfaceRows()
            }
        }
        .listStyle(.insetGrouped)
        .groundBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isAdjusting) {
            AdjustBalanceView(viewModel: viewModel)
        }
        .sheet(item: $formViewModel) { formViewModel in
            TransactionFormView(viewModel: formViewModel)
        }
        .alert(deletionTitle, isPresented: $isConfirmingDeletion) {
            Button("wallet.delete", role: .destructive) {
                Task { await delete() }
            }
            Button("form.cancel", role: .cancel) {}
        } message: {
            Text("review.delete.message")
        }
        .alert(failureKey ?? "form.error.save", isPresented: isShowingFailure) {
            Button("form.ok", role: .cancel) {}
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
        .onChange(of: viewModel.balance?.wallet.name, initial: true) { _, storedName in
            name = storedName ?? ""
        }
    }

    // MARK: - Sections

    /// Adjust Balance, then the name field, which renames when the owner leaves it.
    private var manageSection: some View {
        Section {
            Button("wallet.adjust", systemImage: "slider.horizontal.3") {
                viewModel.startAdjusting()
                isAdjusting = true
            }
            LabeledContent("wallet.name") {
                TextField("wallet.name", text: $name)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .focused($isNameFocused)
                    .onChange(of: isNameFocused) { _, isFocused in
                        guard !isFocused else {
                            return
                        }
                        Task { await rename() }
                    }
            }
        }
    }

    /// Notification app names whose alerts route to this wallet, with an inline field to add more.
    private func sourceAppsSection(for wallet: Wallet) -> some View {
        Section {
            ForEach(wallet.sourceAppNames, id: \.self) { appName in
                Text(verbatim: appName)
            }
            .onDelete { offsets in
                Task { await removeSourceApps(at: offsets) }
            }
            addSourceAppRow
        } header: {
            Text("wallet.sourceApps")
        } footer: {
            Text("wallet.sourceApps.footer")
        }
    }

    @ViewBuilder
    private var addSourceAppRow: some View {
        let field = TextField("wallet.sourceApps.placeholder", text: $newSourceApp)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .onSubmit {
                Task { await addSourceApp() }
            }
        let button = Button("wallet.sourceApps.add") {
            Task { await addSourceApp() }
        }
        .buttonStyle(.borderless)
        .disabled(!canAddSourceApp)

        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                field
                button
            }
        } else {
            HStack(spacing: 12) {
                field
                button
            }
        }
    }

    /// The wallet's transactions by day; adjustments are not tappable, every other row opens the edit sheet.
    private var historySections: some View {
        ForEach(viewModel.sections, id: \.day) { section in
            Section {
                ForEach(section.rows) { row in
                    historyRow(row)
                }
            } header: {
                Text(section.day, format: .dateTime.weekday(.wide).day().month(.wide).year())
            }
        }
    }

    @ViewBuilder
    private func historyRow(_ row: WalletDetailViewModel.Row) -> some View {
        let transactionRow = TransactionRow(
            transaction: row.transaction,
            category: row.category,
            wallets: viewModel.walletsByID,
            dateFormat: TransactionRow.timeOnly
        )
        if viewModel.canEdit(row.transaction) {
            Button {
                formViewModel = makeFormViewModel(.edit(row.transaction))
            } label: {
                transactionRow
            }
            .foregroundStyle(.primary)
        } else {
            transactionRow
        }
    }

    /// Delete, available only while no transaction uses the wallet; otherwise the footer says why.
    private var deleteSection: some View {
        Section {
            Button("wallet.delete", role: .destructive) {
                isConfirmingDeletion = true
            }
            .disabled(!viewModel.canDelete)
        } footer: {
            if !viewModel.canDelete {
                Text("wallet.delete.inUse")
            }
        }
    }

    // MARK: - Actions

    private func rename() async {
        guard let storedName = viewModel.balance?.wallet.name, name != storedName else {
            return
        }
        do {
            try await viewModel.rename(to: name)
        } catch DomainError.duplicateWalletName {
            failureKey = "wallet.error.duplicateName"
            name = storedName
        } catch {
            failureKey = "form.error.save"
            name = storedName
        }
    }

    private func addSourceApp() async {
        let trimmed = newSourceApp.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let existing = viewModel.balance?.wallet.sourceAppNames else {
            return
        }
        do {
            try await viewModel.updateSourceApps(existing + [trimmed])
            newSourceApp = ""
        } catch DomainError.sourceAppInUse {
            failureKey = "wallet.error.sourceAppInUse"
        } catch {
            failureKey = "form.error.save"
        }
    }

    private func removeSourceApps(at offsets: IndexSet) async {
        guard var updated = viewModel.balance?.wallet.sourceAppNames else {
            return
        }
        updated.remove(atOffsets: offsets)
        do {
            try await viewModel.updateSourceApps(updated)
        } catch DomainError.sourceAppInUse {
            failureKey = "wallet.error.sourceAppInUse"
        } catch {
            failureKey = "form.error.save"
        }
    }

    private func delete() async {
        do {
            try await viewModel.delete()
            dismiss()
        } catch DomainError.walletInUse {
            failureKey = "wallet.delete.inUse"
        } catch {
            failureKey = "form.error.save"
        }
    }

    // MARK: - Text

    private var canAddSourceApp: Bool {
        !newSourceApp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var title: String {
        guard let wallet = viewModel.balance?.wallet else {
            return ""
        }
        return WalletDisplayName.name(for: wallet, language: AppLanguage(locale: locale))
    }

    /// "Delete “BCA”?", the same title a category deletion asks.
    private var deletionTitle: Text {
        Text("form.category.delete.title \(title)")
    }

    // MARK: - Bindings

    private var isShowingFailure: Binding<Bool> {
        Binding(
            get: { failureKey != nil },
            set: { isShowing in
                if !isShowing {
                    failureKey = nil
                }
            }
        )
    }
}

// MARK: - Adjust balance

/// The sheet that takes the balance the bank app shows and records the difference.
private struct AdjustBalanceView: View {
    // MARK: - Properties

    @Bindable var viewModel: WalletDetailViewModel
    @State private var isSaving = false
    @State private var hasFailed = false
    @FocusState private var isAmountFocused: Bool
    @Environment(\.dismiss) private var dismiss

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 4) {
                        Text(verbatim: "Rp")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        TextField("wallet.balance.current", text: $viewModel.adjustText)
                            .keyboardType(.decimalPad)
                            .focused($isAmountFocused)
                            .accessibilityLabel(Text("wallet.balance.current"))
                    }
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                } header: {
                    Text("wallet.balance.current")
                } footer: {
                    Text("wallet.adjust.footer")
                }
                .surfaceRows()
            }
            .groundBackground()
            .navigationTitle(Text("wallet.adjust"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("form.cancel", role: .cancel) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("form.save") {
                        Task { await save() }
                    }
                    .disabled(!viewModel.canAdjust || isSaving)
                }
            }
            .alert("form.error.save", isPresented: $hasFailed) {
                Button("form.ok", role: .cancel) {}
            }
            .disabled(isSaving)
        }
        .presentationDetents([.medium])
        .task {
            isAmountFocused = true
        }
    }

    // MARK: - Actions

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await viewModel.adjust()
            dismiss()
        } catch {
            hasFailed = true
        }
    }
}

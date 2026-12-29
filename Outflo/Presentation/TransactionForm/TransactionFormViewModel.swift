//
//  TransactionFormViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import Observation
import os

/// Why the form refused to save a scanned receipt.
nonisolated enum ReceiptFormError: Error {
    /// A notification already recorded this payment, so the owner has to choose first.
    case matchFound
}

/// State for the sheet that adds, edits or reviews one transaction; identity drives `.sheet(item:)`.
@Observable
@MainActor
final class TransactionFormViewModel: Identifiable {
    // MARK: - Types

    /// What the form is for.
    enum Mode: Equatable {
        /// A new manual transaction, saved as confirmed.
        case add
        /// A new manual transaction that starts on Transfer.
        case addTransfer
        /// A new transaction prefilled from a scanned receipt, saved as confirmed.
        case scan(ReceiptDraft)
        /// An existing transaction; its review status stays as it is.
        case edit(Transaction)
        /// A pending transaction from the Review queue; the primary action saves, then confirms.
        case review(Transaction)
        /// A pending transaction from the Review queue opened pre-switched to a transfer.
        case reviewAsTransfer(Transaction)

        /// True when saving creates a transaction instead of changing one.
        var isNew: Bool {
            switch self {
            case .add, .addTransfer, .scan: true
            case .edit, .review, .reviewAsTransfer: false
            }
        }
    }

    /// What decides which notification matches a scanned receipt; a change means looking again.
    struct ReceiptMatchKey: Equatable {
        let amount: Decimal?
        let date: Date
        let kind: FormKind?
    }

    /// What the owner records; adjustments never open the form.
    enum FormKind: Hashable {
        case expense, income, transfer

        /// The kind the transaction is stored as.
        var transactionKind: TransactionKind {
            switch self {
            case .expense: .expense
            case .income: .income
            case .transfer: .transfer
            }
        }

        /// The kind of category it uses; nil for a transfer.
        var categoryKind: CategoryKind? {
            transactionKind.categoryKind
        }

        /// The form kind of a stored transaction; nil for an unknown kind or an adjustment.
        init?(_ kind: TransactionKind?) {
            switch kind {
            case .expense: self = .expense
            case .income: self = .income
            case .transfer: self = .transfer
            case .adjustment, nil: return nil
            }
        }
    }

    /// A side of a transfer.
    enum TransferSide {
        case from, to
    }

    /// The person on one side of a transfer, which makes it a loan or a repayment.
    struct PartyChoice: Equatable {
        let side: TransferSide
        let party: MoneyOwedParty
        let name: String
    }

    // MARK: - State

    /// What the form is for.
    let mode: Mode
    /// The amount as typed, in the chosen language's number format.
    var amountText = ""
    /// What the transaction does; nil only for a stored row whose kind couldn't be read, until the owner picks one.
    var kind: FormKind? {
        didSet { applyKindChange(from: oldValue) }
    }
    /// The chosen category; nil keeps a reviewed or edited transaction uncategorized.
    var category: Domain.Category?
    /// A free-text note; blank is stored as no note.
    var note = ""
    /// The store or recipient on a scanned receipt; unused in every other mode.
    var store = ""
    /// When the transaction happened.
    var date: Date
    /// The wallet the money moved in or out of; the source ("From") of a transfer.
    var wallet: Wallet? {
        didSet { removeParty(on: .from, for: wallet) }
    }
    /// The receiving wallet ("To") of a transfer.
    var destinationWallet: Wallet? {
        didSet { removeParty(on: .to, for: destinationWallet) }
    }
    /// The person on one side of the transfer; that side then has no wallet.
    private(set) var partyChoice: PartyChoice?
    /// Every category, by name.
    private(set) var categories: [Domain.Category] = []
    /// Every wallet, in display order, for the wallet picker.
    private(set) var wallets: [Wallet] = []
    /// Who owes what, without the transaction being edited.
    private(set) var moneyOwed = MoneyOwedOverview.empty
    /// Rule offered after saving a labeled transaction whose category changed or whose guess was confirmed.
    private(set) var ruleSuggestion: CategoryRuleSuggestion?
    /// Other pending transactions that match `ruleSuggestion` after it is remembered.
    private(set) var pendingMatchCount = 0
    /// The notification that already recorded the scanned payment; saving waits until the owner merges or separates it.
    private(set) var receiptMatch: Transaction?

    /// False until the wallets load; saving then keeps the stored wallets instead of the empty pickers.
    @ObservationIgnored private var walletsLoaded = false
    /// True once the owner explicitly picks a category in the picker.
    @ObservationIgnored private var didPickCategory = false
    /// Matches the owner kept separate, so they aren't offered again in this form.
    @ObservationIgnored private var separateMatchIDs: Set<UUID> = []

    /// Categories deleted while the form was open, so saving never writes one back.
    @ObservationIgnored private var deletedCategoryIDs: Set<UUID> = []
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let updateTransaction: UpdateTransaction
    @ObservationIgnored private let addManualTransaction: AddManualTransaction
    @ObservationIgnored private let addTransfer: AddTransfer
    @ObservationIgnored private let saveMoneyOwedTransfer: SaveMoneyOwedTransfer
    @ObservationIgnored private let getMoneyOwed: GetMoneyOwed
    @ObservationIgnored private let confirmTransaction: ConfirmTransaction
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let getWallets: GetWallets
    @ObservationIgnored private let addCategory: AddCategory
    /// Named apart from `deleteCategory(_:)`, which wraps it.
    @ObservationIgnored private let categoryDeletion: DeleteCategory
    @ObservationIgnored private let countCategoryTransactions: CountCategoryTransactions
    @ObservationIgnored private let suggestCategoryRule: SuggestCategoryRule
    @ObservationIgnored private let rememberCategoryRule: RememberCategoryRule
    @ObservationIgnored private let countRuleMatches: CountRuleMatches
    @ObservationIgnored private let applyCategoryRuleToPending: ApplyCategoryRuleToPending
    @ObservationIgnored private let findReceiptMatch: FindReceiptMatch?
    /// Named apart from `mergeReceipt()`, which wraps it.
    @ObservationIgnored private let receiptMerge: MergeReceipt?
    @ObservationIgnored private let mergeScannedTransfer: MergeScannedTransfer?
    private static let deletedMoneyOwedKey = "moneyOwed.deleted"
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "TransactionFormViewModel")

    // MARK: - Init

    /// Creates the form, prefilled from the transaction in `edit` and `review` mode, or from the receipt in `scan` mode.
    /// - Parameters:
    ///   - language: decides which separators the amount uses ("31,000" in English, "31.000" in Indonesian).
    ///   - findReceiptMatch: needed in `scan` mode only.
    ///   - mergeReceipt: needed in `scan` mode only.
    ///   - mergeScannedTransfer: needed in `scan` mode only.
    ///   - now: the default date of a new transaction.
    init(
        mode: Mode,
        language: AppLanguage,
        updateTransaction: UpdateTransaction,
        addManualTransaction: AddManualTransaction,
        addTransfer: AddTransfer,
        saveMoneyOwedTransfer: SaveMoneyOwedTransfer,
        getMoneyOwed: GetMoneyOwed,
        confirmTransaction: ConfirmTransaction,
        getCategories: GetCategories,
        getWallets: GetWallets,
        addCategory: AddCategory,
        deleteCategory: DeleteCategory,
        countCategoryTransactions: CountCategoryTransactions,
        suggestCategoryRule: SuggestCategoryRule,
        rememberCategoryRule: RememberCategoryRule,
        countRuleMatches: CountRuleMatches,
        applyCategoryRuleToPending: ApplyCategoryRuleToPending,
        findReceiptMatch: FindReceiptMatch? = nil,
        mergeReceipt: MergeReceipt? = nil,
        mergeScannedTransfer: MergeScannedTransfer? = nil,
        now: @Sendable () -> Date
    ) {
        self.mode = mode
        self.language = language
        self.updateTransaction = updateTransaction
        self.addManualTransaction = addManualTransaction
        self.addTransfer = addTransfer
        self.saveMoneyOwedTransfer = saveMoneyOwedTransfer
        self.getMoneyOwed = getMoneyOwed
        self.confirmTransaction = confirmTransaction
        self.getCategories = getCategories
        self.getWallets = getWallets
        self.addCategory = addCategory
        categoryDeletion = deleteCategory
        self.countCategoryTransactions = countCategoryTransactions
        self.suggestCategoryRule = suggestCategoryRule
        self.rememberCategoryRule = rememberCategoryRule
        self.countRuleMatches = countRuleMatches
        self.applyCategoryRuleToPending = applyCategoryRuleToPending
        self.findReceiptMatch = findReceiptMatch
        receiptMerge = mergeReceipt
        self.mergeScannedTransfer = mergeScannedTransfer
        date = now()
        guard let transaction = existingTransaction else {
            kind = mode == .addTransfer ? .transfer : .expense
            if let suggestion = receiptDraft?.suggestion {
                prefill(from: suggestion)
            }
            return
        }
        if case .reviewAsTransfer = mode {
            kind = .transfer
        } else {
            kind = FormKind(transaction.kind)
        }
        date = transaction.date
        note = transaction.note ?? ""
        if let amount = transaction.amount {
            amountText = AmountInput.text(for: amount, language: language)
        }
    }

    // MARK: - Derived

    /// The transaction being edited or reviewed; nil for a new one.
    var existingTransaction: Transaction? {
        switch mode {
        case .add, .addTransfer, .scan: nil
        case .edit(let transaction), .review(let transaction), .reviewAsTransfer(let transaction): transaction
        }
    }

    /// The scanned receipt; nil in every other mode.
    var receiptDraft: ReceiptDraft? {
        guard case .scan(let draft) = mode else { return nil }
        return draft
    }

    /// False for a scanned receipt, which can't be a loan or a repayment.
    var offersPeople: Bool {
        receiptDraft == nil
    }

    /// The people who can stand on `side`: only those who still owe can give money back.
    func parties(for side: TransferSide) -> [MoneyOwed] {
        guard offersPeople else { return [] }
        return side == .from ? moneyOwed.active : moneyOwed.active + moneyOwed.settled
    }

    /// The person giving back more than they owe; nil when the amount fits.
    var exceededMoneyOwed: MoneyOwed? {
        guard kind == .transfer, let partyChoice, partyChoice.side == .from,
              case .existing(let id) = partyChoice.party, let amount else {
            return nil
        }
        return (moneyOwed.active + moneyOwed.settled).first { $0.id == id && amount > $0.remainingAmount }
    }

    /// Changes whenever the matching notification has to be looked up again.
    var receiptMatchKey: ReceiptMatchKey {
        ReceiptMatchKey(amount: amount, date: date, kind: kind)
    }

    /// The wallet of `receiptMatch`, if it has one and wallets are loaded.
    var receiptMatchWallet: Wallet? {
        guard let walletID = receiptMatch?.walletID else { return nil }
        return wallets.first { $0.id == walletID }
    }

    /// False while a scanned transfer still needs its wallets before it can merge with `receiptMatch`.
    var canMergeReceipt: Bool {
        guard receiptMatch != nil else { return false }
        guard kind == .transfer else { return true }
        return destinationWallet != nil && mergeSourceWalletID != nil && !mergesIntoSameWallet
    }

    /// True when a merged transfer would leave and enter the same wallet.
    var mergesIntoSameWallet: Bool {
        guard kind == .transfer, receiptMatch != nil, let mergeSourceWalletID else { return false }
        return mergeSourceWalletID == destinationWallet?.id
    }

    /// Where a merged transfer's money leaves from; the notification's wallet wins over From.
    private var mergeSourceWalletID: UUID? {
        receiptMatch?.walletID ?? wallet?.id
    }

    /// The typed amount, or nil when it is not a number in the chosen language's format.
    var amount: Decimal? {
        AmountInput.parse(amountText, language: language)
    }

    /// The categories of the chosen kind, sorted by display name with Other last; empty for a transfer or an unchosen kind.
    var visibleCategories: [Domain.Category] {
        guard let categoryKind = kind?.categoryKind else {
            return []
        }
        return CategoryDisplayName.sorted(categories.filter { $0.kind == categoryKind }, language: language)
    }

    /// The category pointed to by `ruleSuggestion`, if loaded.
    var ruleSuggestionCategory: Domain.Category? {
        guard let suggestion = ruleSuggestion else {
            return nil
        }
        return categories.first { $0.id == suggestion.categoryID }
    }

    /// True when the amount is above zero, a kind is chosen, and its rows are complete:
    /// a category for a new expense or income, two different wallets for a transfer. False while `receiptMatch` waits for an answer.
    var canSave: Bool {
        guard receiptMatch == nil, let amount, amount > 0, let kind else {
            return false
        }
        switch kind {
        case .expense, .income:
            return !mode.isNew || category != nil
        case .transfer:
            if let partyChoice {
                let otherWallet = partyChoice.side == .to ? wallet : destinationWallet
                return otherWallet != nil && exceededMoneyOwed == nil
            }
            guard let wallet, let destinationWallet else {
                return false
            }
            return wallet.id != destinationWallet.id
        }
    }

    /// The chosen wallets whose balance this transaction won't change, because it is older than their opening balance.
    var walletsOpenedLater: [Wallet] {
        let chosenWallets: [Wallet?] = switch kind {
        case .expense, .income: [wallet]
        case .transfer: [wallet, destinationWallet]
        case nil: []
        }
        return chosenWallets.compactMap(\.self).filter { $0.isBeforeOpeningBalance(date) }
    }

    // MARK: - Actions

    /// Loads the categories and wallets and selects the transaction's own.
    func load() async {
        do {
            categories = try await getCategories()
        } catch {
            Self.logger.error("Categories failed: \(error.localizedDescription, privacy: .public)")
        }
        do {
            wallets = try await getWallets()
            walletsLoaded = true
        } catch {
            Self.logger.error("Wallets failed: \(error.localizedDescription, privacy: .public)")
        }
        do {
            moneyOwed = try await getMoneyOwed(excluding: existingTransaction?.id)
        } catch {
            Self.logger.error("Money owed failed: \(error.localizedDescription, privacy: .public)")
        }
        if category == nil, kind == .expense, let categoryID = receiptDraft?.suggestion.categoryID {
            category = categories.first { $0.id == categoryID }
        }
        guard let transaction = existingTransaction else {
            return
        }
        let initial: Transaction = if case .reviewAsTransfer = mode {
            transaction.convertingKind(to: .transfer)
        } else {
            transaction
        }
        if category == nil, let categoryID = initial.categoryID {
            category = categories.first { $0.id == categoryID }
        }
        if wallet == nil, partyChoice?.side != .from, let walletID = initial.walletID {
            wallet = wallets.first { $0.id == walletID }
        }
        if destinationWallet == nil, partyChoice?.side != .to, let destinationWalletID = initial.destinationWalletID {
            destinationWallet = wallets.first { $0.id == destinationWalletID }
        }
        if partyChoice == nil, initial.kind == .transfer, let moneyOwedID = initial.moneyOwedID {
            let item = (moneyOwed.active + moneyOwed.settled).first { $0.id == moneyOwedID }
            partyChoice = PartyChoice(
                side: initial.walletID == nil ? .from : .to,
                party: .existing(id: moneyOwedID),
                name: item?.name ?? Localizer.string(Self.deletedMoneyOwedKey, language: language)
            )
        }
    }

    /// Puts a person on `side`, in place of its wallet and of any person on the other side.
    func choose(_ party: MoneyOwedParty, name: String, side: TransferSide) {
        partyChoice = PartyChoice(side: side, party: party, name: name)
        switch side {
        case .from: wallet = nil
        case .to: destinationWallet = nil
        }
    }

    /// Selects `category` and marks it as explicitly chosen by the owner, clearing any guessed flag on save.
    func pick(_ category: Domain.Category) {
        self.category = category
        didPickCategory = true
    }

    /// Creates a category of the chosen kind named `name`, adds it to the picker and selects it.
    /// - Throws: `DomainError.duplicateCategoryName` when the name is taken, `.categoryKindMismatch` for a transfer.
    func createCategory(named name: String) async throws {
        guard let categoryKind = kind?.categoryKind else {
            throw DomainError.categoryKindMismatch
        }
        let created = try await addCategory(name: name, kind: categoryKind)
        categories.append(created)
        categories.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        pick(created)
    }

    /// True for categories that can be deleted: owner-created and removable presets, never myBCA or Other.
    func canDelete(_ category: Domain.Category) -> Bool {
        category.canBeDeleted
    }

    /// How many transactions use `category`, for the delete confirmation; 0 when counting fails.
    func transactionCount(for category: Domain.Category) async -> Int {
        do {
            return try await countCategoryTransactions(categoryID: category.id)
        } catch {
            Self.logger.error("Count failed: \(error.localizedDescription, privacy: .public)")
            return 0
        }
    }

    /// Deletes `category` (its transactions become uncategorized) and clears it from the form if selected.
    /// - Throws: `DomainError.cannotDeleteBCACategory` for a myBCA category.
    func deleteCategory(_ category: Domain.Category) async throws {
        try await categoryDeletion(id: category.id)
        deletedCategoryIDs.insert(category.id)
        categories.removeAll { $0.id == category.id }
        if self.category?.id == category.id {
            self.category = nil
        }
    }

    /// Stores the form: a new transaction or transfer, or the edited one with its status unchanged.
    /// - Throws: `DomainError.invalidAmount` when the form can't be saved (no amount, kind, category or wallets),
    ///   `ReceiptFormError.matchFound` when a notification recorded a scanned payment in the meantime.
    func save() async throws {
        guard let amount, let kind, canSave else {
            throw DomainError.invalidAmount
        }
        if kind == .transfer, let partyChoice {
            try await saveLinkedTransfer(with: partyChoice, amount: amount)
            return
        }
        guard let existing = existingTransaction else {
            await refreshReceiptMatch()
            guard receiptMatch == nil else {
                throw ReceiptFormError.matchFound
            }
            let added = try await add(kind, amount: amount)
            await evaluateStoreRule(for: added)
            return
        }
        var transaction = existing.convertingKind(to: kind.transactionKind)
        transaction.amount = amount
        transaction.note = trimmedNote
        transaction.date = date
        if kind != .transfer {
            transaction.categoryID = category?.id ?? transaction.categoryID.flatMap { deletedCategoryIDs.contains($0) ? nil : $0 }
            if didPickCategory {
                transaction.categoryGuessed = false
            }
        }
        if walletsLoaded {
            transaction.walletID = wallet?.id
            transaction.destinationWalletID = kind == .transfer ? destinationWallet?.id : nil
            // Two wallets now: a person who was on one side is gone.
            if kind == .transfer {
                transaction.moneyOwedID = nil
            }
        }
        try await updateTransaction(transaction)
        await evaluateRuleSuggestion(before: existing, after: transaction)
    }

    /// Saves the form, then confirms the transaction (the Review "Confirm" button).
    func confirm() async throws {
        try await save()
        guard let transaction = existingTransaction else {
            return
        }
        try await confirmTransaction(id: transaction.id)
    }

    /// Looks for the notification that already recorded a scanned expense or transfer. Does nothing in the other modes.
    func refreshReceiptMatch() async {
        guard receiptDraft != nil else {
            return
        }
        let key = receiptMatchKey
        guard kind == .expense || kind == .transfer, let amount, amount > 0 else {
            receiptMatch = nil
            return
        }
        var found: Transaction?
        do {
            found = try await findReceiptMatch?.callAsFunction(amount: amount, date: date)
        } catch {
            Self.logger.error("Receipt match failed: \(error.localizedDescription, privacy: .public)")
        }
        // The owner may have edited the form while the search ran; the newer search decides.
        guard key == receiptMatchKey else {
            return
        }
        receiptMatch = found.flatMap { separateMatchIDs.contains($0.id) ? nil : $0 }
    }

    /// Keeps the scanned payment apart from `receiptMatch`, which isn't offered again in this form.
    func keepSeparate() {
        guard let match = receiptMatch else {
            return
        }
        separateMatchIDs.insert(match.id)
        receiptMatch = nil
    }

    /// Adds the form's details to `receiptMatch` and confirms it, instead of saving a new transaction.
    /// A scanned transfer turns it into that transfer.
    /// - Throws: `DomainError.notFound` when that transaction was edited or deleted in the meantime,
    ///   `.missingWallet` or `.sameWallet` when a transfer's wallets don't work.
    func mergeReceipt() async throws {
        guard let match = receiptMatch else {
            throw DomainError.notFound
        }
        let merged = try await (kind == .transfer ? mergeTransfer(into: match) : mergeExpense(into: match))
        receiptMatch = nil
        await evaluateStoreRule(for: merged)
    }

    /// Remembers `ruleSuggestion` and counts other pending transactions it can update.
    func rememberSuggestedRule() async throws {
        guard let suggestion = ruleSuggestion else {
            return
        }
        _ = try await rememberCategoryRule(suggestion)
        pendingMatchCount = try await countRuleMatches(suggestion)
    }

    /// Applies `ruleSuggestion` to other matching pending transactions.
    func applySuggestedRuleToPending() async throws {
        guard let suggestion = ruleSuggestion else {
            return
        }
        _ = try await applyCategoryRuleToPending(suggestion)
    }

    // MARK: - Helpers

    private func evaluateRuleSuggestion(before: Transaction, after: Transaction) async {
        do {
            ruleSuggestion = try await suggestCategoryRule(before: before, after: after)
        } catch {
            Self.logger.error("Rule suggestion failed: \(error.localizedDescription, privacy: .public)")
            ruleSuggestion = nil
        }
    }

    private func saveLinkedTransfer(with choice: PartyChoice, amount: Decimal) async throws {
        guard let ownWallet = choice.side == .to ? wallet : destinationWallet else {
            throw DomainError.missingWallet
        }
        let saved = try await saveMoneyOwedTransfer(
            id: existingTransaction?.id,
            opened: existingTransaction,
            amount: amount,
            date: date,
            note: trimmedNote,
            party: choice.party,
            direction: choice.side == .to ? .lent(fromWalletID: ownWallet.id) : .returned(toWalletID: ownWallet.id)
        )
        // Confirming may still fail; a retry must not add a new person twice.
        if let moneyOwedID = saved.moneyOwedID {
            partyChoice = PartyChoice(side: choice.side, party: .existing(id: moneyOwedID), name: choice.name)
        }
    }

    private func removeParty(on side: TransferSide, for chosenWallet: Wallet?) {
        if chosenWallet != nil, partyChoice?.side == side {
            partyChoice = nil
        }
    }

    private func mergeExpense(into match: Transaction) async throws -> Transaction {
        guard let receiptMerge else {
            throw DomainError.notFound
        }
        return try await receiptMerge(
            into: match,
            store: trimmedStore,
            note: trimmedNote,
            categoryID: category?.id,
            walletID: wallet?.id
        )
    }

    private func mergeTransfer(into match: Transaction) async throws -> Transaction {
        guard let mergeScannedTransfer else {
            throw DomainError.notFound
        }
        guard let destinationWallet else {
            throw DomainError.missingWallet
        }
        return try await mergeScannedTransfer(
            into: match,
            note: trimmedNote,
            fromWalletID: wallet?.id,
            toWalletID: destinationWallet.id
        )
    }

    /// Offers to remember the scanned store's category, unless a rule already maps that store to it.
    private func evaluateStoreRule(for saved: Transaction) async {
        guard receiptDraft != nil, let store = trimmedStore, let category, saved.kind?.categoryKind != nil else {
            return
        }
        var after = saved
        after.label = store
        after.categoryID = category.id
        var before = after
        before.categoryID = nil
        await evaluateRuleSuggestion(before: before, after: after)
    }

    private func prefill(from suggestion: ReceiptSuggestion) {
        if let amount = suggestion.amount {
            amountText = AmountInput.text(for: amount, language: language)
        }
        store = suggestion.store ?? ""
        date = suggestion.date
    }

    private func add(_ kind: FormKind, amount: Decimal) async throws -> Transaction {
        let source: TransactionSource = receiptDraft == nil ? .manual : .scan
        switch kind {
        case .expense, .income:
            guard let category, let categoryKind = kind.categoryKind else {
                throw DomainError.invalidAmount
            }
            return try await addManualTransaction(
                kind: categoryKind,
                amount: amount,
                categoryID: category.id,
                walletID: wallet?.id,
                note: ReceiptNote.combined(existing: nil, store: trimmedStore, note: trimmedNote),
                date: date,
                label: trimmedStore,
                source: source
            )
        case .transfer:
            guard let wallet, let destinationWallet else {
                throw DomainError.missingWallet
            }
            // The store field is hidden for a transfer, so its text isn't stored.
            return try await addTransfer(
                fromWalletID: wallet.id,
                toWalletID: destinationWallet.id,
                amount: amount,
                note: trimmedNote,
                date: date,
                source: source
            )
        }
    }

    /// Clears a category of the other kind and, for a stored row, shows the wallets Domain's conversion gives it.
    private func applyKindChange(from oldKind: FormKind?) {
        guard kind != oldKind, let kind else {
            return
        }
        if let category, category.kind != kind.categoryKind {
            self.category = nil
        }
        guard let existingTransaction else {
            return
        }
        let converted = existingTransaction.convertingKind(to: kind.transactionKind)
        let choice = partyChoice
        wallet = wallets.first { $0.id == converted.walletID }
        destinationWallet = wallets.first { $0.id == converted.destinationWalletID }
        // The person is kept while another kind is shown, for when the owner switches back.
        if let choice {
            partyChoice = choice
            if kind == .transfer {
                choose(choice.party, name: choice.name, side: choice.side)
            }
        }
    }

    private var trimmedNote: String? {
        Self.trimmed(note)
    }

    private var trimmedStore: String? {
        Self.trimmed(store)
    }

    private static func trimmed(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

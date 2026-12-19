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

/// State for the sheet that adds, edits or reviews one transaction; identity drives `.sheet(item:)`.
@Observable
@MainActor
final class TransactionFormViewModel: Identifiable {
    // MARK: - Types

    /// What the form is for.
    enum Mode: Equatable {
        /// A new manual transaction, saved as confirmed.
        case add
        /// An existing transaction; its review status stays as it is.
        case edit(Transaction)
        /// A pending transaction from the Review queue; the primary action saves, then confirms.
        case review(Transaction)
    }

    // MARK: - Constants

    private static let currencyPrefix = "Rp"
    private static let posixLocale = Locale(identifier: "en_US_POSIX")
    private static let fractionDigits = 0...2
    /// Digits between grouping separators ("1,000,000").
    private static let digitsPerGroup = 3

    // MARK: - State

    /// What the form is for.
    let mode: Mode
    /// The amount as typed, in the chosen language's number format.
    var amountText = ""
    /// The chosen category; nil keeps a reviewed or edited transaction uncategorized.
    var category: Domain.Category?
    /// A free-text note; blank is stored as no note.
    var note = ""
    /// When the transaction happened.
    var date: Date
    /// Every category, by name, for the picker.
    private(set) var categories: [Domain.Category] = []

    /// Categories deleted while the form was open, so saving never writes one back.
    @ObservationIgnored private var deletedCategoryIDs: Set<UUID> = []
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let updateTransaction: UpdateTransaction
    @ObservationIgnored private let addManualTransaction: AddManualTransaction
    @ObservationIgnored private let confirmTransaction: ConfirmTransaction
    @ObservationIgnored private let getCategories: GetCategories
    @ObservationIgnored private let addCategory: AddCategory
    /// Named apart from `deleteCategory(_:)`, which wraps it.
    @ObservationIgnored private let categoryDeletion: DeleteCategory
    @ObservationIgnored private let countCategoryTransactions: CountCategoryTransactions
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "TransactionFormViewModel")

    // MARK: - Init

    /// Creates the form, prefilled from the transaction in `edit` and `review` mode.
    /// - Parameters:
    ///   - language: decides which separators the amount uses ("31,000" in English, "31.000" in Indonesian).
    ///   - now: the default date of a new transaction.
    init(
        mode: Mode,
        language: AppLanguage,
        updateTransaction: UpdateTransaction,
        addManualTransaction: AddManualTransaction,
        confirmTransaction: ConfirmTransaction,
        getCategories: GetCategories,
        addCategory: AddCategory,
        deleteCategory: DeleteCategory,
        countCategoryTransactions: CountCategoryTransactions,
        now: @Sendable () -> Date
    ) {
        self.mode = mode
        self.language = language
        self.updateTransaction = updateTransaction
        self.addManualTransaction = addManualTransaction
        self.confirmTransaction = confirmTransaction
        self.getCategories = getCategories
        self.addCategory = addCategory
        categoryDeletion = deleteCategory
        self.countCategoryTransactions = countCategoryTransactions
        date = now()
        guard let transaction = existingTransaction else {
            return
        }
        date = transaction.date
        note = transaction.note ?? ""
        if let amount = transaction.amount {
            amountText = amount.formatted(.number.locale(language.formattingLocale).precision(.fractionLength(Self.fractionDigits)))
        }
    }

    // MARK: - Derived

    /// The transaction being edited or reviewed; nil in `add` mode.
    var existingTransaction: Transaction? {
        switch mode {
        case .add: nil
        case .edit(let transaction), .review(let transaction): transaction
        }
    }

    /// The typed amount, or nil when it is not a number in the chosen language's format.
    var amount: Decimal? {
        Self.parseAmount(amountText, language: language)
    }

    /// True when the amount is above zero and, for a new transaction, a category is chosen.
    var canSave: Bool {
        guard let amount, amount > 0 else {
            return false
        }
        return mode != .add || category != nil
    }

    // MARK: - Actions

    /// Loads the categories and selects the transaction's own.
    func load() async {
        do {
            categories = try await getCategories()
        } catch {
            Self.logger.error("Categories failed: \(error.localizedDescription, privacy: .public)")
        }
        guard category == nil, let categoryID = existingTransaction?.categoryID else {
            return
        }
        category = categories.first { $0.id == categoryID }
    }

    /// Creates a category named `name`, adds it to the picker and selects it.
    /// - Throws: `DomainError.duplicateCategoryName` when the name is taken.
    func createCategory(named name: String) async throws {
        let created = try await addCategory(name: name)
        categories.append(created)
        categories.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        category = created
    }

    /// True for categories the owner created; myBCA categories come back with the next notification.
    func canDelete(_ category: Domain.Category) -> Bool {
        category.origin == .user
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

    /// Stores the form: a new manual transaction, or the edited one with its status unchanged.
    /// - Throws: `DomainError.invalidAmount` when the amount is missing or not above zero.
    func save() async throws {
        guard let amount, canSave else {
            throw DomainError.invalidAmount
        }
        guard var transaction = existingTransaction else {
            guard let category else {
                throw DomainError.invalidAmount
            }
            _ = try await addManualTransaction(amount: amount, categoryID: category.id, note: trimmedNote, date: date)
            return
        }
        transaction.amount = amount
        transaction.categoryID = category?.id ?? transaction.categoryID.flatMap { deletedCategoryIDs.contains($0) ? nil : $0 }
        transaction.note = trimmedNote
        transaction.date = date
        try await updateTransaction(transaction)
    }

    /// Saves the form, then confirms the transaction (the Review "Confirm" button).
    func confirm() async throws {
        try await save()
        guard let transaction = existingTransaction else {
            return
        }
        try await confirmTransaction(id: transaction.id)
    }

    // MARK: - Helpers

    private var trimmedNote: String? {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Reads "31,000" / "7,500.50" in English and "31.000" / "7.500,50" in Indonesian; an optional "Rp" is ignored.
    private static func parseAmount(_ text: String, language: AppLanguage) -> Decimal? {
        let locale = language.formattingLocale
        let groupingSeparator = locale.groupingSeparator ?? ","
        let decimalSeparator = locale.decimalSeparator ?? "."
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix(currencyPrefix) {
            cleaned = String(cleaned.dropFirst(currencyPrefix.count)).trimmingCharacters(in: .whitespaces)
        }
        let parts = cleaned.components(separatedBy: decimalSeparator)
        guard parts.count <= 2, let integerPart = parts.first,
              let wholeDigits = groupedDigits(integerPart, separator: groupingSeparator) else {
            return nil
        }
        let fraction = parts.count == 2 ? parts[1] : ""
        guard fraction.allSatisfy(isASCIIDigit) else {
            return nil
        }
        return Decimal(string: fraction.isEmpty ? wholeDigits : wholeDigits + "." + fraction, locale: posixLocale)
    }

    /// The digits of `text` when its grouping is valid ("1,000,000" in English): groups after the first have exactly 3 digits.
    /// A misplaced separator ("1,5" in English, "1.5" in Indonesian) returns nil instead of silently reading 15.
    private static func groupedDigits(_ text: String, separator: String) -> String? {
        let groups = text.components(separatedBy: separator)
        guard let first = groups.first, !first.isEmpty, groups.allSatisfy({ $0.allSatisfy(isASCIIDigit) }) else {
            return nil
        }
        let laterGroupsAreThousands = groups.dropFirst().allSatisfy { $0.count == digitsPerGroup }
        guard groups.count == 1 || (first.count <= digitsPerGroup && laterGroupsAreThousands) else {
            return nil
        }
        return groups.joined()
    }

    private static func isASCIIDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }
}

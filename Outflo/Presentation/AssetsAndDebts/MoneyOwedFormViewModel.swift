//
//  MoneyOwedFormViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import Observation

/// State for the sheet that adds or edits money owed to the owner.
@Observable
@MainActor
final class MoneyOwedFormViewModel: Identifiable {
    // MARK: - State

    /// The item being edited; nil for a new one.
    let moneyOwed: MoneyOwed?
    var name: String
    /// What is still owed, as typed.
    var amountText: String
    /// True when a return date is set; off for a new item.
    var hasDueDate: Bool
    /// Any moment on the return day; ignored while `hasDueDate` is false.
    var dueDate: Date
    /// True from the first tap on Save or Delete; it stays true after a success, while the sheet closes.
    private(set) var isSaving = false

    /// What the form held when it opened, to notice changes.
    @ObservationIgnored private var initialDraft: MoneyOwedDraft?
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let addMoneyOwed: AddMoneyOwed
    @ObservationIgnored private let updateMoneyOwed: UpdateMoneyOwed
    @ObservationIgnored private let deleteMoneyOwed: DeleteMoneyOwed

    // MARK: - Init

    /// Creates the view model; an item without a date gets one month from now once the owner turns the date on.
    /// - Parameters:
    ///   - moneyOwed: the item to edit; nil adds one.
    ///   - language: decides the amount's separators.
    ///   - calendar: the same calendar the use cases use.
    init(
        moneyOwed: MoneyOwed?,
        language: AppLanguage,
        addMoneyOwed: AddMoneyOwed,
        updateMoneyOwed: UpdateMoneyOwed,
        deleteMoneyOwed: DeleteMoneyOwed,
        calendar: Calendar,
        now: () -> Date
    ) {
        self.moneyOwed = moneyOwed
        self.language = language
        self.addMoneyOwed = addMoneyOwed
        self.updateMoneyOwed = updateMoneyOwed
        self.deleteMoneyOwed = deleteMoneyOwed
        self.calendar = calendar
        name = moneyOwed?.name ?? ""
        // A settled item starts empty instead of with a 0 the owner would have to delete first.
        amountText = moneyOwed.flatMap { $0.isSettled ? nil : AmountInput.text(for: $0.remainingAmount, language: language) } ?? ""
        hasDueDate = moneyOwed?.dueDate != nil
        let today = now()
        dueDate = moneyOwed?.dueDate ?? calendar.date(byAdding: .month, value: 1, to: today) ?? today
        initialDraft = draft
    }

    // MARK: - Derived

    /// True when every field is valid and, for an existing item, something changed.
    var canSave: Bool {
        guard !isSaving, draft != nil else {
            return false
        }
        return moneyOwed == nil || hasChanges
    }

    /// True for a stored item with something still owed and no unsaved change, which a receipt would ignore.
    var canRecordReceipt: Bool {
        guard let moneyOwed, !isSaving else {
            return false
        }
        return !moneyOwed.isSettled && !hasChanges
    }

    /// True for a changed field, also when it is now invalid.
    private var hasChanges: Bool {
        draft != initialDraft
    }

    /// The fields as a draft; nil while one of them is not valid.
    private var draft: MoneyOwedDraft? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              let remaining = typedRemaining,
              remaining > 0 || moneyOwed != nil else {
            return nil
        }
        return MoneyOwedDraft(name: trimmedName, remainingAmount: remaining, dueDate: draftDueDate)
    }

    /// The typed remainder; for a settled item an empty field still means 0.
    private var typedRemaining: Decimal? {
        if amountText.isEmpty, moneyOwed?.isSettled == true {
            return 0
        }
        return AmountInput.parse(amountText, language: language)
    }

    /// The chosen date, or nil without one; the stored date while the day is the same, so another time of day is no change.
    private var draftDueDate: Date? {
        guard hasDueDate else {
            return nil
        }
        guard let stored = moneyOwed?.dueDate, calendar.isDate(dueDate, inSameDayAs: stored) else {
            return dueDate
        }
        return stored
    }

    // MARK: - Actions

    /// Stores the item.
    /// - Returns: false when it is already being saved, so a second tap does nothing.
    /// - Throws: `DomainError.invalidAmount` when a field is not valid; `.notFound` when the item is gone.
    @discardableResult
    func save() async throws -> Bool {
        guard !isSaving else {
            return false
        }
        guard canSave, let draft else {
            throw DomainError.invalidAmount
        }
        isSaving = true
        do {
            if let moneyOwed {
                try await updateMoneyOwed(id: moneyOwed.id, draft: draft)
            } else {
                try await addMoneyOwed(draft)
            }
        } catch {
            isSaving = false
            throw error
        }
        return true
    }

    /// Deletes the item being edited.
    func delete() async throws {
        guard let moneyOwed, !isSaving else {
            return
        }
        isSaving = true
        do {
            try await deleteMoneyOwed(id: moneyOwed.id)
        } catch {
            isSaving = false
            throw error
        }
    }
}

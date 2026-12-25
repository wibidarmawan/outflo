//
//  DebtFormViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation
import Observation

/// State for the sheet that adds or edits one debt.
@Observable
@MainActor
final class DebtFormViewModel: Identifiable {
    // MARK: - Constants

    /// How many payments the form shows; the rest is one tap away.
    static let shownPaymentCount = 3

    // MARK: - State

    /// The debt being edited; nil for a new one.
    let debt: Debt?
    /// Every payment recorded on the debt, the last recorded first. Complete from the start, so the open form never grows.
    let payments: [DebtPayment]
    /// Decides day boundaries; the same calendar the use cases use.
    let calendar: Calendar
    var name: String
    /// What is left to pay, as typed.
    var amountText: String
    /// Any moment on the due day.
    var dueDate: Date
    var repeatsMonthly: Bool
    /// The monthly installment as typed; empty means none, and a one-time debt ignores it.
    var installmentText: String
    /// True from the first tap on Save, Delete or Undo Last Payment; it stays true after a success, while the sheet closes.
    private(set) var isSaving = false

    /// What the form held when it opened, to notice changes.
    @ObservationIgnored private var initialDraft: DebtDraft?
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let addDebt: AddDebt
    @ObservationIgnored private let updateDebt: UpdateDebt
    @ObservationIgnored private let deleteDebt: DeleteDebt
    @ObservationIgnored private let undoLastDebtPayment: UndoLastDebtPayment

    // MARK: - Init

    /// Creates the view model; a new debt is due one month from now.
    /// - Parameters:
    ///   - debt: the debt to edit; nil adds one.
    ///   - payments: the debt's payments, the last recorded first.
    ///   - language: decides the amounts' separators.
    ///   - calendar: the same calendar the use cases use.
    init(
        debt: Debt?,
        payments: [DebtPayment],
        language: AppLanguage,
        addDebt: AddDebt,
        updateDebt: UpdateDebt,
        deleteDebt: DeleteDebt,
        undoLastDebtPayment: UndoLastDebtPayment,
        calendar: Calendar,
        now: () -> Date
    ) {
        self.debt = debt
        self.payments = payments
        self.language = language
        self.addDebt = addDebt
        self.updateDebt = updateDebt
        self.deleteDebt = deleteDebt
        self.undoLastDebtPayment = undoLastDebtPayment
        self.calendar = calendar
        name = debt?.name ?? ""
        // A paid-off debt starts empty instead of with a 0 the owner would have to delete first.
        amountText = debt.flatMap { $0.isPaidOff ? nil : AmountInput.text(for: $0.remainingAmount, language: language) } ?? ""
        let today = now()
        dueDate = debt?.dueDate ?? calendar.date(byAdding: .month, value: 1, to: today) ?? today
        repeatsMonthly = debt?.repeatsMonthly ?? false
        installmentText = debt?.monthlyInstallment.map { AmountInput.text(for: $0, language: language) } ?? ""
        initialDraft = draft
    }

    // MARK: - Derived

    /// True when every field is valid and, for an existing debt, something changed.
    var canSave: Bool {
        guard !isSaving, draft != nil else {
            return false
        }
        return debt == nil || hasChanges
    }

    /// True for a stored debt with something left and no unsaved change, which a payment would ignore.
    var canRecordPayment: Bool {
        guard let debt, !isSaving else {
            return false
        }
        return !debt.isPaidOff && !hasChanges
    }

    /// The payments the form shows.
    var recentPayments: [DebtPayment] {
        Array(payments.prefix(Self.shownPaymentCount))
    }

    /// What all payments add up to.
    var totalPaid: Decimal {
        payments.reduce(0) { $0 + $1.amount }
    }

    /// True for a stored monthly debt or one with payments; the choice in the form doesn't count, so the section stays put.
    var showsHistory: Bool {
        debt?.repeatsMonthly == true || !payments.isEmpty
    }

    /// True when there is a payment to undo and no unsaved change, which undoing would ignore.
    var canUndoPayment: Bool {
        undoResult != nil && !isSaving && !hasChanges
    }

    /// The debt without its last payment; nil when nothing was paid.
    var undoResult: Debt? {
        guard let debt, let lastPayment = payments.first else {
            return nil
        }
        return debt.undoing(lastPayment, calendar: calendar)
    }

    /// True for a changed field, also when it is now invalid.
    private var hasChanges: Bool {
        draft != initialDraft
    }

    /// The fields as a draft; nil while one of them is not valid.
    private var draft: DebtDraft? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              let remaining = typedRemaining,
              remaining > 0 || debt != nil else {
            return nil
        }
        let typedInstallment = installmentText.trimmingCharacters(in: .whitespacesAndNewlines)
        var installment: Decimal?
        if repeatsMonthly, !typedInstallment.isEmpty {
            // A misplaced separator blocks saving instead of dropping the installment.
            guard let parsed = AmountInput.parse(typedInstallment, language: language), parsed > 0 else {
                return nil
            }
            installment = parsed
        }
        return DebtDraft(
            name: trimmedName,
            remainingAmount: remaining,
            dueDate: draftDueDate,
            repeatsMonthly: repeatsMonthly,
            monthlyInstallment: installment
        )
    }

    /// The typed remainder; for a paid-off debt an empty field still means 0.
    private var typedRemaining: Decimal? {
        if amountText.isEmpty, debt?.isPaidOff == true {
            return 0
        }
        return AmountInput.parse(amountText, language: language)
    }

    /// The chosen date; the stored one while the day is the same, so another time of day is no change.
    private var draftDueDate: Date {
        guard let debt, calendar.isDate(dueDate, inSameDayAs: debt.dueDate) else {
            return dueDate
        }
        return debt.dueDate
    }

    // MARK: - Actions

    /// Stores the debt.
    /// - Returns: false when it is already being saved, so a second tap does nothing.
    /// - Throws: `DomainError.invalidAmount` when a field is not valid; `.notFound` when the debt is gone.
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
            if let debt {
                try await updateDebt(id: debt.id, draft: draft)
            } else {
                try await addDebt(draft)
            }
        } catch {
            isSaving = false
            throw error
        }
        return true
    }

    /// Takes back the last payment.
    /// - Returns: false when it is already being taken back, so a second tap doesn't undo another one.
    /// - Throws: `DomainError.notFound` when the debt or a payment on it is gone.
    @discardableResult
    func undoLastPayment() async throws -> Bool {
        guard !isSaving else {
            return false
        }
        guard canUndoPayment, let debt else {
            throw DomainError.notFound
        }
        isSaving = true
        do {
            try await undoLastDebtPayment(debtID: debt.id)
        } catch {
            isSaving = false
            throw error
        }
        return true
    }

    /// Deletes the debt being edited.
    func delete() async throws {
        guard let debt, !isSaving else {
            return
        }
        isSaving = true
        do {
            try await deleteDebt(id: debt.id)
        } catch {
            isSaving = false
            throw error
        }
    }
}

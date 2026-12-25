//
//  DebtPaymentViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation
import Observation

/// State for recording one payment on a debt.
@Observable
@MainActor
final class DebtPaymentViewModel: Identifiable {
    // MARK: - State

    /// The debt before the payment.
    let debt: Debt
    /// Decides the next due date; the same calendar the use case uses.
    let calendar: Calendar
    /// What was paid, as typed.
    var amountText: String
    /// Any moment on the day it was paid; only a monthly debt keeps it.
    var paidAt: Date
    /// When the screen opened: a payment can't be in the future.
    let latestPaidAt: Date
    /// True from the first tap on Save; it stays true after a success, while the sheet closes.
    private(set) var isSaving = false

    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let recordDebtPayment: RecordDebtPayment

    // MARK: - Init

    /// Creates the view model with the suggested payment filled in, if there is one.
    /// - Parameters:
    ///   - language: decides the amount's separators.
    ///   - now: the clock; the payment starts out as made now.
    init(debt: Debt, language: AppLanguage, recordDebtPayment: RecordDebtPayment, calendar: Calendar, now: () -> Date) {
        self.debt = debt
        self.language = language
        self.recordDebtPayment = recordDebtPayment
        self.calendar = calendar
        amountText = debt.suggestedPayment.map { AmountInput.text(for: $0, language: language) } ?? ""
        let openedAt = now()
        paidAt = openedAt
        latestPaidAt = openedAt
    }

    // MARK: - Derived

    /// True when the payment goes into the debt's history, with the day it was paid.
    var recordsHistory: Bool {
        debt.repeatsMonthly
    }

    /// The debt after the typed payment; nil while the amount is not valid.
    var result: Debt? {
        amount.flatMap { try? debt.paying($0, calendar: calendar) }
    }

    /// True when the typed amount is more than what is left.
    var exceedsRemaining: Bool {
        amount.map { $0 > debt.remainingAmount } ?? false
    }

    /// True when the typed amount can be recorded.
    var canSave: Bool {
        !isSaving && result != nil
    }

    private var amount: Decimal? {
        AmountInput.parse(amountText, language: language)
    }

    // MARK: - Actions

    /// Records the payment.
    /// - Returns: false when it is already being recorded, so a second tap doesn't pay twice.
    /// - Throws: `DomainError.invalidAmount` when the amount is not valid; `.invalidDate` for a day in the future;
    ///   `.notFound` when the debt is gone.
    @discardableResult
    func save() async throws -> Bool {
        guard !isSaving else {
            return false
        }
        guard canSave, let amount else {
            throw DomainError.invalidAmount
        }
        isSaving = true
        do {
            try await recordDebtPayment(id: debt.id, amount: amount, paidAt: paidAt)
        } catch {
            isSaving = false
            throw error
        }
        return true
    }
}

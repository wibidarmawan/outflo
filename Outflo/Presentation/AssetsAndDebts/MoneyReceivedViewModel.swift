//
//  MoneyReceivedViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import Observation

/// State for recording money that came back.
@Observable
@MainActor
final class MoneyReceivedViewModel: Identifiable {
    // MARK: - State

    /// The item before the receipt.
    let moneyOwed: MoneyOwed
    /// Decides which day the return date is on; the same calendar the use cases use.
    let calendar: Calendar
    /// What came back, as typed.
    var amountText: String
    /// True from the first tap on Save; it stays true after a success, while the sheet closes.
    private(set) var isSaving = false

    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let recordMoneyReceived: RecordMoneyReceived

    // MARK: - Init

    /// Creates the view model with everything that is still owed filled in.
    /// - Parameter language: decides the amount's separators.
    init(moneyOwed: MoneyOwed, language: AppLanguage, recordMoneyReceived: RecordMoneyReceived, calendar: Calendar) {
        self.moneyOwed = moneyOwed
        self.language = language
        self.recordMoneyReceived = recordMoneyReceived
        self.calendar = calendar
        amountText = AmountInput.text(for: moneyOwed.remainingAmount, language: language)
    }

    // MARK: - Derived

    /// The item after the typed receipt; nil while the amount is not valid.
    var result: MoneyOwed? {
        amount.flatMap { try? moneyOwed.receiving($0) }
    }

    /// True when the typed amount is more than what is still owed.
    var exceedsRemaining: Bool {
        amount.map { $0 > moneyOwed.remainingAmount } ?? false
    }

    /// True when the typed amount can be recorded.
    var canSave: Bool {
        !isSaving && result != nil
    }

    private var amount: Decimal? {
        AmountInput.parse(amountText, language: language)
    }

    // MARK: - Actions

    /// Records the receipt.
    /// - Returns: false when it is already being recorded, so a second tap doesn't count twice.
    /// - Throws: `DomainError.invalidAmount` when the amount is not valid; `.notFound` when the item is gone.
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
            try await recordMoneyReceived(id: moneyOwed.id, amount: amount)
        } catch {
            isSaving = false
            throw error
        }
        return true
    }
}

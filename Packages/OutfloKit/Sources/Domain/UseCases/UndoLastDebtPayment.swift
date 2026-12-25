//
//  UndoLastDebtPayment.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Takes back the payment recorded last on a debt.
public struct UndoLastDebtPayment: Sendable {
    private let debts: any DebtRepository
    private let getDebtPayments: GetDebtPayments
    private let calendar: Calendar

    /// Creates the use case.
    /// - Parameter calendar: decides whether the due date still comes from the payment.
    public init(debts: any DebtRepository, calendar: Calendar) {
        self.debts = debts
        getDebtPayments = GetDebtPayments(debts: debts)
        self.calendar = calendar
    }

    /// Removes the last payment of the debt `debtID` and gives the debt back its amount and due date.
    /// - Throws: `DomainError.notFound` when the debt or a payment on it is not stored.
    @discardableResult
    public func callAsFunction(debtID: UUID) async throws -> Debt {
        guard let debt = try await debts.debt(id: debtID),
              let payment = try await getDebtPayments(debtID: debtID).first else {
            throw DomainError.notFound
        }
        let undone = debt.undoing(payment, calendar: calendar)
        try await debts.save(undone, removingPayment: payment.id)
        return undone
    }
}

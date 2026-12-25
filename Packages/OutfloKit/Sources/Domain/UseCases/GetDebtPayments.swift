//
//  GetDebtPayments.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Lists the recorded payments of one debt.
public struct GetDebtPayments: Sendable {
    private let debts: any DebtRepository

    /// Creates the use case.
    public init(debts: any DebtRepository) {
        self.debts = debts
    }

    /// Returns the payments of the debt `debtID`, the last recorded first; ones recorded together go by the later due date.
    public func callAsFunction(debtID: UUID) async throws -> [DebtPayment] {
        try await debts.payments(debtID: debtID).sorted { ($0.recordedAt, $0.dueDate) > ($1.recordedAt, $1.dueDate) }
    }
}

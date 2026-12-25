//
//  DeleteDebt.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Deletes a debt and its payment history.
public struct DeleteDebt: Sendable {
    private let debts: any DebtRepository

    /// Creates the use case.
    public init(debts: any DebtRepository) {
        self.debts = debts
    }

    /// Removes the debt `id`; does nothing when it is not stored.
    public func callAsFunction(id: UUID) async throws {
        try await debts.delete(id: id)
    }
}

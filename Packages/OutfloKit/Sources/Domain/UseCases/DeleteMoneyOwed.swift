//
//  DeleteMoneyOwed.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Deletes money owed to the owner.
public struct DeleteMoneyOwed: Sendable {
    private let moneyOwed: any MoneyOwedRepository

    /// Creates the use case.
    public init(moneyOwed: any MoneyOwedRepository) {
        self.moneyOwed = moneyOwed
    }

    /// Removes the item `id`; does nothing when it is not stored.
    public func callAsFunction(id: UUID) async throws {
        try await moneyOwed.delete(id: id)
    }
}

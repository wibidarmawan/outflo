//
//  MoneyOwedRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Foundation

/// Stores the money others owe the owner.
public protocol MoneyOwedRepository: Sendable {
    func all() async throws -> [MoneyOwed]
    /// The item with `id`, or nil when it is not stored.
    func moneyOwed(id: UUID) async throws -> MoneyOwed?
    /// Inserts or updates by `id`.
    func save(_ moneyOwed: MoneyOwed) async throws
    /// Inserts or updates the transaction and the item it lends to or gets back from, in one write.
    func save(_ transaction: Transaction, with moneyOwed: MoneyOwed) async throws
    /// Removes the item with `id`; does nothing when it is not stored.
    func delete(id: UUID) async throws
}

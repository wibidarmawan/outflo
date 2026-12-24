//
//  DebtRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Stores debts.
public protocol DebtRepository: Sendable {
    func all() async throws -> [Debt]
    /// The debt with `id`, or nil when it is not stored.
    func debt(id: UUID) async throws -> Debt?
    /// Inserts or updates by `id`.
    func save(_ debt: Debt) async throws
    /// Removes the debt with `id`; does nothing when it is not stored.
    func delete(id: UUID) async throws
}

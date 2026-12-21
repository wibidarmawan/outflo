//
//  CategoryRuleRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Persistence boundary for learned category rules.
public protocol CategoryRuleRepository: Sendable {
    /// Returns every stored category rule.
    func all() async throws -> [CategoryRule]
    /// Inserts a new rule or updates an existing one with the same `id`.
    func save(_ rule: CategoryRule) async throws
    /// Removes the rule with the given `id`; a missing id is a no-op.
    func delete(id: UUID) async throws
    /// Removes every rule pointing at `categoryID` in a single write.
    func deleteAll(categoryID: UUID) async throws
}

//
//  CategoryRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Stores categories.
public protocol CategoryRepository: Sendable {
    func all() async throws -> [Category]
    func category(named: String) async throws -> Category?
    /// Inserts or updates by `id`.
    func save(_ category: Category) async throws
    /// Removes the category with `id`; does nothing when it is not stored.
    func delete(id: UUID) async throws
}

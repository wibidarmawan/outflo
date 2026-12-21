//
//  TransactionRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation

/// Stores transactions.
public protocol TransactionRepository: Sendable {
    func all() async throws -> [Transaction]
    /// Transactions dated in the half-open range `[from, to)`.
    func transactions(from: Date, to: Date) async throws -> [Transaction]
    func transaction(id: UUID) async throws -> Transaction?
    /// Inserts or updates by `id`.
    func save(_ transaction: Transaction) async throws
    /// Inserts or updates each transaction by `id`, in one write.
    func saveAll(_ transactions: [Transaction]) async throws
    func delete(id: UUID) async throws
    /// Deletes every transaction matching `ids`, in one write.
    func deleteAll(ids: [UUID]) async throws
    /// Clears `categoryID` from every transaction that uses it, in one write.
    func uncategorize(categoryID: UUID) async throws
}

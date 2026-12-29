//
//  ModelContext+Transaction.swift
//  Data
//
//  Created by Wibi Darmawan on 29/12/26.
//

import Domain
import Foundation
import SwiftData

extension ModelContext {
    /// Inserts or updates `transaction` without saving.
    func stage(_ transaction: Domain.Transaction) throws {
        if let existing = try transactionModel(id: transaction.id) {
            existing.update(from: transaction)
        } else {
            insert(TransactionModel(transaction))
        }
    }

    /// The record of the transaction with `id`, or nil when it is not stored.
    func transactionModel(id: UUID) throws -> TransactionModel? {
        var descriptor = FetchDescriptor<TransactionModel>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }
}

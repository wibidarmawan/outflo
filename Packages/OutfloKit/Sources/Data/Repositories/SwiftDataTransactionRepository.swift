//
//  SwiftDataTransactionRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Domain
import Foundation
import SwiftData

/// Stores transactions in SwiftData on its own serial model context.
@ModelActor
public actor SwiftDataTransactionRepository: TransactionRepository {
    public func all() throws -> [Transaction] {
        try modelContext.fetch(FetchDescriptor<TransactionModel>()).map(\.entity)
    }

    public func transactions(from start: Date, to end: Date) throws -> [Transaction] {
        let descriptor = FetchDescriptor<TransactionModel>(predicate: #Predicate { $0.date >= start && $0.date < end })
        return try modelContext.fetch(descriptor).map(\.entity)
    }

    public func transaction(id: UUID) throws -> Transaction? {
        try modelContext.transactionModel(id: id)?.entity
    }

    public func save(_ transaction: Transaction) throws {
        try modelContext.stage(transaction)
        try modelContext.commit()
    }

    public func saveAll(_ transactions: [Transaction]) throws {
        guard !transactions.isEmpty else {
            return
        }
        for transaction in transactions {
            try modelContext.stage(transaction)
        }
        try modelContext.commit()
    }

    public func delete(id: UUID) throws {
        guard let existing = try modelContext.transactionModel(id: id) else {
            return
        }
        modelContext.delete(existing)
        try modelContext.commit()
    }

    public func deleteAll(ids: [UUID]) throws {
        guard !ids.isEmpty else {
            return
        }
        var deletedAny = false
        for id in Set(ids) {
            if let existing = try modelContext.transactionModel(id: id) {
                modelContext.delete(existing)
                deletedAny = true
            }
        }
        if deletedAny {
            try modelContext.commit()
        }
    }

    public func uncategorize(categoryID: UUID) throws {
        let descriptor = FetchDescriptor<TransactionModel>(predicate: #Predicate { $0.categoryID == categoryID })
        let models = try modelContext.fetch(descriptor)
        guard !models.isEmpty else {
            return
        }
        for model in models {
            model.categoryID = nil
        }
        try modelContext.commit()
    }
}

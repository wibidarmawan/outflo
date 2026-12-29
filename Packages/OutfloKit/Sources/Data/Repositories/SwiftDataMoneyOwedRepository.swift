//
//  SwiftDataMoneyOwedRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import SwiftData

/// Stores money owed to the owner in SwiftData on its own serial model context.
@ModelActor
public actor SwiftDataMoneyOwedRepository: MoneyOwedRepository {
    public func all() throws -> [MoneyOwed] {
        try modelContext.fetch(FetchDescriptor<MoneyOwedModel>()).map(\.entity)
    }

    public func moneyOwed(id: UUID) throws -> MoneyOwed? {
        try model(id: id)?.entity
    }

    public func save(_ moneyOwed: MoneyOwed) throws {
        try stage(moneyOwed)
        try modelContext.commit()
    }

    public func save(_ transaction: Domain.Transaction, with moneyOwed: MoneyOwed) throws {
        try modelContext.stage(transaction)
        try stage(moneyOwed)
        try modelContext.commit()
    }

    public func delete(id: UUID) throws {
        guard let existing = try model(id: id) else {
            return
        }
        modelContext.delete(existing)
        try modelContext.commit()
    }

    // MARK: - Helpers

    /// Inserts or updates `moneyOwed` in the context without saving.
    private func stage(_ moneyOwed: MoneyOwed) throws {
        if let existing = try model(id: moneyOwed.id) {
            existing.update(from: moneyOwed)
        } else {
            modelContext.insert(MoneyOwedModel(moneyOwed))
        }
    }

    private func model(id: UUID) throws -> MoneyOwedModel? {
        var descriptor = FetchDescriptor<MoneyOwedModel>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}

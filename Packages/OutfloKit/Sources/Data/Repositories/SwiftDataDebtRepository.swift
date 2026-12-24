//
//  SwiftDataDebtRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation
import SwiftData

/// Stores debts in SwiftData on its own serial model context.
@ModelActor
public actor SwiftDataDebtRepository: DebtRepository {
    public func all() throws -> [Debt] {
        try modelContext.fetch(FetchDescriptor<DebtModel>()).map(\.entity)
    }

    public func debt(id: UUID) throws -> Debt? {
        try model(id: id)?.entity
    }

    public func save(_ debt: Debt) throws {
        if let existing = try model(id: debt.id) {
            existing.update(from: debt)
        } else {
            modelContext.insert(DebtModel(debt))
        }
        try commit()
    }

    public func delete(id: UUID) throws {
        guard let existing = try model(id: id) else {
            return
        }
        modelContext.delete(existing)
        try commit()
    }

    /// Saves, or drops the change when that fails: a retry would otherwise read it back and record a payment twice.
    private func commit() throws {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    private func model(id: UUID) throws -> DebtModel? {
        var descriptor = FetchDescriptor<DebtModel>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}

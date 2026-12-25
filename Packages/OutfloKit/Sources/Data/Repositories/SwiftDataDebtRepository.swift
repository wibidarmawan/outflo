//
//  SwiftDataDebtRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import Foundation
import SwiftData

/// Stores debts and their payments in SwiftData on its own serial model context.
@ModelActor
public actor SwiftDataDebtRepository: DebtRepository {
    public func all() throws -> [Debt] {
        try modelContext.fetch(FetchDescriptor<DebtModel>()).map(\.entity)
    }

    public func debt(id: UUID) throws -> Debt? {
        try model(id: id)?.entity
    }

    public func payments(debtID: UUID) throws -> [DebtPayment] {
        try paymentModels(debtID: debtID).map(\.entity)
    }

    public func save(_ debt: Debt) throws {
        try insertOrUpdate(debt)
        try modelContext.commit()
    }

    public func save(_ debt: Debt, adding payment: DebtPayment) throws {
        try insertOrUpdate(debt)
        modelContext.insert(DebtPaymentModel(payment))
        try modelContext.commit()
    }

    public func save(_ debt: Debt, removingPayment id: UUID) throws {
        let removed = try modelContext.fetch(FetchDescriptor<DebtPaymentModel>(predicate: #Predicate { $0.id == id }))
        try insertOrUpdate(debt)
        removed.forEach(modelContext.delete)
        try modelContext.commit()
    }

    public func delete(id: UUID) throws {
        guard let existing = try model(id: id) else {
            return
        }
        try paymentModels(debtID: id).forEach(modelContext.delete)
        modelContext.delete(existing)
        try modelContext.commit()
    }

    // MARK: - Helpers

    /// Leaves the change pending, so the caller can commit it together with a payment.
    private func insertOrUpdate(_ debt: Debt) throws {
        if let existing = try model(id: debt.id) {
            existing.update(from: debt)
        } else {
            modelContext.insert(DebtModel(debt))
        }
    }

    private func paymentModels(debtID: UUID) throws -> [DebtPaymentModel] {
        try modelContext.fetch(FetchDescriptor<DebtPaymentModel>(predicate: #Predicate { $0.debtID == debtID }))
    }

    private func model(id: UUID) throws -> DebtModel? {
        var descriptor = FetchDescriptor<DebtModel>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}

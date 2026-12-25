//
//  DebtRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Foundation

/// Stores debts and the payments recorded on them.
public protocol DebtRepository: Sendable {
    func all() async throws -> [Debt]
    /// The debt with `id`, or nil when it is not stored.
    func debt(id: UUID) async throws -> Debt?
    /// Inserts or updates by `id`.
    func save(_ debt: Debt) async throws
    /// Removes the debt with `id` and its payments; does nothing when it is not stored.
    func delete(id: UUID) async throws
    /// The payments recorded on the debt `debtID`, in no particular order.
    func payments(debtID: UUID) async throws -> [DebtPayment]
    /// Saves `debt` and inserts `payment` in one step: both are stored, or neither is.
    func save(_ debt: Debt, adding payment: DebtPayment) async throws
    /// Saves `debt` and removes the payment `id` in one step: both happen, or neither does.
    func save(_ debt: Debt, removingPayment id: UUID) async throws
}

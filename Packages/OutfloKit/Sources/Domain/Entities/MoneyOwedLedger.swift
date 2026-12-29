//
//  MoneyOwedLedger.swift
//  Domain
//
//  Created by Wibi Darmawan on 29/12/26.
//

import Foundation

/// Adds up what linked transactions lent and got back.
public enum MoneyOwedLedger {
    /// What the transactions add to the item `id`.
    /// - Parameter countedOnly: false also counts rows that don't count yet.
    public static func net(for id: UUID, in transactions: [Transaction], countedOnly: Bool) -> Decimal {
        transactions
            .filter { !countedOnly || $0.isCounted }
            .reduce(0) { $0 + $1.moneyOwedEffect(on: id) }
    }

    /// Whether the transaction `id` may become `new`, or be deleted when nil: false only when that leaves less than
    /// nothing owed on `item` and less than before. Rows that don't count yet are included.
    /// - Parameter item: The item as stored.
    public static func fits(_ item: MoneyOwed, replacing id: UUID, with new: Transaction?, in transactions: [Transaction]) -> Bool {
        let after = transactions.filter { $0.id != id } + [new].compactMap(\.self)
        let owedBefore = item.remainingAmount + net(for: item.id, in: transactions, countedOnly: false)
        let owedAfter = item.remainingAmount + net(for: item.id, in: after, countedOnly: false)
        return owedAfter >= 0 || owedAfter >= owedBefore
    }
}

extension MoneyOwedRepository {
    /// Checks every item linked to `stored` or `new` before `stored` becomes `new`, or is deleted when nil.
    /// - Throws: `DomainError.moneyOwedBelowZero` when the change takes back a loan that was repaid.
    func validateRemaining(
        replacing stored: Transaction,
        with new: Transaction?,
        in transactions: any TransactionRepository
    ) async throws {
        let ids = Set([stored.moneyOwedID, new?.moneyOwedID].compactMap(\.self))
        guard !ids.isEmpty else {
            return
        }
        let rows = try await transactions.all()
        for id in ids {
            guard let item = try await moneyOwed(id: id) else {
                continue
            }
            guard MoneyOwedLedger.fits(item, replacing: stored.id, with: new, in: rows) else {
                throw DomainError.moneyOwedBelowZero
            }
        }
    }
}

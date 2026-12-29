//
//  SaveMoneyOwedTransfer.swift
//  Domain
//
//  Created by Wibi Darmawan on 29/12/26.
//

import Foundation

/// Who a linked transfer is with.
public enum MoneyOwedParty: Equatable, Sendable {
    case existing(id: UUID)
    /// Someone without an item yet; saving creates it.
    case new(name: String)
}

/// Which way the money of a linked transfer goes, and through which wallet.
public enum MoneyOwedDirection: Equatable, Sendable {
    case lent(fromWalletID: UUID)
    case returned(toWalletID: UUID)
}

/// Saves a loan or a repayment as a transfer between a wallet and a person.
public struct SaveMoneyOwedTransfer: Sendable {
    private let transactions: any TransactionRepository
    private let moneyOwed: any MoneyOwedRepository
    private let wallets: any WalletRepository
    private let now: @Sendable () -> Date

    /// Creates the use case.
    public init(
        transactions: any TransactionRepository,
        moneyOwed: any MoneyOwedRepository,
        wallets: any WalletRepository,
        now: @escaping @Sendable () -> Date
    ) {
        self.transactions = transactions
        self.moneyOwed = moneyOwed
        self.wallets = wallets
        self.now = now
    }

    /// Adds a confirmed transfer, or turns the transaction `id` into one, keeping its status and original texts.
    /// - Parameter opened: The transaction as the form showed it, so a note merged since then isn't erased.
    /// - Throws: `DomainError.invalidAmount` unless `amount` is above 0; `.notFound` for an unknown transaction,
    ///   wallet or item; `.missingName` for a blank new name; `.exceedsMoneyOwed` for a repayment larger than what
    ///   is owed; `.moneyOwedBelowZero` when the change takes back a loan that was repaid; `.cannotChangeAdjustment`.
    @discardableResult
    public func callAsFunction(
        id: UUID?,
        opened: Transaction? = nil,
        amount: Decimal,
        date: Date,
        note: String?,
        party: MoneyOwedParty,
        direction: MoneyOwedDirection
    ) async throws -> Transaction {
        guard amount > 0 else {
            throw DomainError.invalidAmount
        }
        let rows = try await transactions.all()
        let stored = rows.first { $0.id == id }
        guard id == nil || stored != nil else {
            throw DomainError.notFound
        }
        guard stored?.kind != .adjustment else {
            throw DomainError.cannotChangeAdjustment
        }
        try await validateWallet(of: direction)
        let item = try await item(for: party, direction: direction, stored: stored)

        var row = stored ?? Transaction(
            amount: amount, date: date, status: .confirmed, source: .manual, parseResult: .ok, createdAt: now()
        )
        row.amount = amount
        row.date = date
        let mergedSinceOpening = opened.map { $0.pairedRawText == nil && stored?.pairedRawText != nil } ?? false
        row.note = note ?? (mergedSinceOpening ? stored?.note : nil)
        row.kind = .transfer
        row.categoryID = nil
        row.categoryGuessed = false
        row.possiblePromo = false
        switch direction {
        case .lent(let walletID):
            row.walletID = walletID
            row.destinationWalletID = nil
        case .returned(let walletID):
            row.walletID = nil
            row.destinationWalletID = walletID
        }

        // The row stays with a person whose item was deleted.
        guard var item else {
            row.moneyOwedID = stored?.moneyOwedID
            try await validatePreviousItem(of: stored, becoming: row, in: rows)
            try await transactions.save(row)
            return row
        }
        row.moneyOwedID = item.id
        try await validatePreviousItem(of: stored, becoming: row, in: rows)
        guard MoneyOwedLedger.fits(item, replacing: row.id, with: row, in: rows) else {
            throw row.walletID == nil ? DomainError.exceedsMoneyOwed : .moneyOwedBelowZero
        }
        if isNewLoan(row, to: item, stored: stored), isSettled(item, without: row.id, in: rows) {
            item.dueDate = nil
        }
        try await moneyOwed.save(row, with: item)
        return row
    }

    // MARK: - Helpers

    private func validateWallet(of direction: MoneyOwedDirection) async throws {
        let walletID = switch direction {
        case .lent(let id), .returned(let id): id
        }
        guard try await wallets.wallet(id: walletID) != nil else {
            throw DomainError.notFound
        }
    }

    /// The item to link, created for a new person; nil when the row's own item was deleted.
    private func item(for party: MoneyOwedParty, direction: MoneyOwedDirection, stored: Transaction?) async throws -> MoneyOwed? {
        switch party {
        case .existing(let id):
            if let item = try await moneyOwed.moneyOwed(id: id) {
                return item
            }
            guard stored?.moneyOwedID == id else {
                throw DomainError.notFound
            }
            return nil
        case .new(let name):
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty else {
                throw DomainError.missingName
            }
            guard case .lent = direction else {
                throw DomainError.exceedsMoneyOwed
            }
            return MoneyOwed(name: trimmedName, remainingAmount: 0, createdAt: now())
        }
    }

    /// Moving a row to someone else must not leave its old item below zero.
    private func validatePreviousItem(of stored: Transaction?, becoming row: Transaction, in rows: [Transaction]) async throws {
        guard let previousID = stored?.moneyOwedID, previousID != row.moneyOwedID,
              let previous = try await moneyOwed.moneyOwed(id: previousID) else {
            return
        }
        guard MoneyOwedLedger.fits(previous, replacing: row.id, with: row, in: rows) else {
            throw DomainError.moneyOwedBelowZero
        }
    }

    private func isNewLoan(_ row: Transaction, to item: MoneyOwed, stored: Transaction?) -> Bool {
        row.moneyOwedEffect(on: item.id) > 0 && (stored?.moneyOwedEffect(on: item.id) ?? 0) <= 0
    }

    private func isSettled(_ item: MoneyOwed, without id: UUID, in rows: [Transaction]) -> Bool {
        let others = rows.filter { $0.id != id }
        return item.adding(MoneyOwedLedger.net(for: item.id, in: others, countedOnly: true)).isSettled
    }
}

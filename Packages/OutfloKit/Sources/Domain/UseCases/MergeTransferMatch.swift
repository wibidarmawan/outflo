//
//  MergeTransferMatch.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Merges a matched outgoing expense and incoming income into a confirmed transfer plus an optional fee expense.
public struct MergeTransferMatch: Sendable {
    private static let feesPresetKey = "fees"

    private let transactions: any TransactionRepository
    private let categories: any CategoryRepository

    /// Creates the use case.
    public init(
        transactions: any TransactionRepository,
        categories: any CategoryRepository
    ) {
        self.transactions = transactions
        self.categories = categories
    }

    /// Converts the outgoing row into a confirmed transfer, adds a fee expense when needed, and deletes the incoming row.
    /// - Parameter match: The transfer match to merge.
    /// - Throws: `DomainError.notFound` if either transaction is missing, changed, or lacks required wallet/amount data.
    public func callAsFunction(_ match: TransferMatch) async throws {
        let currentTransactions = try await transactions.all()
        guard let currentOutgoing = currentTransactions.first(where: { $0.id == match.outgoing.id }),
              let currentIncoming = currentTransactions.first(where: { $0.id == match.incoming.id }),
              currentOutgoing == match.outgoing,
              currentIncoming == match.incoming,
              let outgoingWalletID = match.outgoing.walletID,
              let incomingWalletID = match.incoming.walletID,
              let outgoingAmount = match.outgoing.amount,
              let incomingAmount = match.incoming.amount else {
            throw DomainError.notFound
        }

        var transfer = match.outgoing
        transfer.kind = .transfer
        transfer.walletID = outgoingWalletID
        transfer.destinationWalletID = incomingWalletID
        transfer.amount = incomingAmount
        transfer.status = .confirmed
        transfer.categoryID = nil
        transfer.categoryGuessed = false
        transfer.counterpartRawText = match.incoming.rawText

        var toSave = [transfer]
        let fee = outgoingAmount - incomingAmount
        if fee > 0 {
            let feeCategoryID = try await resolveFeeCategoryID()
            let feeExpense = Transaction(
                amount: fee,
                date: match.outgoing.date,
                categoryID: feeCategoryID,
                status: .confirmed,
                source: .manual,
                parseResult: .ok,
                createdAt: match.outgoing.date,
                kind: .expense,
                walletID: outgoingWalletID
            )
            toSave.append(feeExpense)
        }

        try await transactions.saveAll(toSave)
        try await transactions.delete(id: match.incoming.id)
    }

    // MARK: - Helpers

    private func resolveFeeCategoryID() async throws -> UUID? {
        let expenseCategories = try await categories.all().filter { $0.kind == .expense }
        if let fees = expenseCategories.first(where: { $0.presetKey == Self.feesPresetKey }) {
            return fees.id
        }
        return expenseCategories.first(where: { $0.presetKey == CategoryPresets.otherKey })?.id
    }
}

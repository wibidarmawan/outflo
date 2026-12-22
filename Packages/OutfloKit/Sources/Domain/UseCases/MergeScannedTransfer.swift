//
//  MergeScannedTransfer.swift
//  Domain
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Foundation

/// Turns the notification expense that recorded a scanned transfer into that transfer, and confirms it.
public struct MergeScannedTransfer: Sendable {
    private let transactions: any TransactionRepository
    private let wallets: any WalletRepository

    /// Creates the use case.
    public init(transactions: any TransactionRepository, wallets: any WalletRepository) {
        self.transactions = transactions
        self.wallets = wallets
    }

    /// Converts `match` without adding a row. Its amount, date, label and original text stay.
    /// - Parameters:
    ///   - match: The notification as it was when the owner was asked.
    ///   - note: The form's note, added after the existing one.
    ///   - fromWalletID: Used only when the notification has no wallet.
    ///   - toWalletID: Where the money went.
    /// - Throws: `DomainError.notFound` when `match` was edited or deleted, or a wallet isn't stored;
    ///   `.missingWallet` when neither side knows the source; `.sameWallet` when both wallets are the same.
    public func callAsFunction(
        into match: Transaction,
        note: String?,
        fromWalletID: UUID?,
        toWalletID: UUID
    ) async throws -> Transaction {
        guard try await transactions.transaction(id: match.id) == match else {
            throw DomainError.notFound
        }
        guard let sourceWalletID = match.walletID ?? fromWalletID else {
            throw DomainError.missingWallet
        }
        guard sourceWalletID != toWalletID else {
            throw DomainError.sameWallet
        }
        guard
            try await wallets.wallet(id: sourceWalletID) != nil,
            try await wallets.wallet(id: toWalletID) != nil
        else {
            throw DomainError.notFound
        }
        var transfer = match.convertingKind(to: .transfer)
        transfer.walletID = sourceWalletID
        transfer.destinationWalletID = toWalletID
        transfer.note = ReceiptNote.combined(existing: match.note, store: nil, note: note)
        transfer.status = .confirmed
        try await transactions.save(transfer)
        return transfer
    }
}

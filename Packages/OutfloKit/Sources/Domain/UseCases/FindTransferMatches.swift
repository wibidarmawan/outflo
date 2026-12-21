//
//  FindTransferMatches.swift
//  Domain
//
//  Created by Wibi Darmawan on 21/12/26.
//

import Foundation

/// Finds pairs of pending notification transactions across wallets that look like one transfer.
public struct FindTransferMatches: Sendable {
    private let transactions: any TransactionRepository
    private let dismissals: any TransferDismissalRepository

    /// Creates the use case.
    public init(
        transactions: any TransactionRepository,
        dismissals: any TransferDismissalRepository
    ) {
        self.transactions = transactions
        self.dismissals = dismissals
    }

    /// Returns qualifying transfer matches, each transaction used at most once, sorted by outgoing date newest first.
    public func callAsFunction() async throws -> [TransferMatch] {
        let allTransactions = try await transactions.all()
        let dismissed = dismissals.dismissedPairs()

        let outgoingCandidates = allTransactions.filter { transaction in
            isEligible(transaction, expectedKind: .expense)
        }
        let incomingCandidates = allTransactions.filter { transaction in
            isEligible(transaction, expectedKind: .income)
        }

        var candidates: [Candidate] = []
        for outgoing in outgoingCandidates {
            guard let outgoingAmount = outgoing.amount, let outgoingWalletID = outgoing.walletID else {
                continue
            }
            for incoming in incomingCandidates {
                guard let incomingAmount = incoming.amount, let incomingWalletID = incoming.walletID else {
                    continue
                }
                guard outgoingWalletID != incomingWalletID else {
                    continue
                }
                let gap = abs(outgoing.date.timeIntervalSince(incoming.date))
                guard gap <= TransferRules.matchWindow else {
                    continue
                }
                let fee = outgoingAmount - incomingAmount
                guard fee >= 0, fee <= TransferRules.feeTolerance else {
                    continue
                }
                let pair = TransferPair(outgoingID: outgoing.id, incomingID: incoming.id)
                guard !dismissed.contains(pair) else {
                    continue
                }
                candidates.append(Candidate(outgoing: outgoing, incoming: incoming, gap: gap))
            }
        }

        candidates.sort(by: Self.isHigherPriority)

        var usedOutgoingIDs: Set<UUID> = []
        var usedIncomingIDs: Set<UUID> = []
        var matches: [TransferMatch] = []

        for candidate in candidates {
            guard !usedOutgoingIDs.contains(candidate.outgoing.id),
                  !usedIncomingIDs.contains(candidate.incoming.id) else {
                continue
            }
            usedOutgoingIDs.insert(candidate.outgoing.id)
            usedIncomingIDs.insert(candidate.incoming.id)
            matches.append(TransferMatch(outgoing: candidate.outgoing, incoming: candidate.incoming))
        }

        return matches.sorted { lhs, rhs in
            if lhs.outgoing.date != rhs.outgoing.date {
                return lhs.outgoing.date > rhs.outgoing.date
            }
            return lhs.outgoing.id.uuidString < rhs.outgoing.id.uuidString
        }
    }

    // MARK: - Helpers

    private struct Candidate {
        let outgoing: Transaction
        let incoming: Transaction
        let gap: TimeInterval
    }

    private func isEligible(_ transaction: Transaction, expectedKind: TransactionKind) -> Bool {
        transaction.kind == expectedKind
            && transaction.status == .pending
            && transaction.source == .notification
            && !transaction.possiblePromo
            && transaction.amount != nil
            && transaction.walletID != nil
    }

    private static func isHigherPriority(_ lhs: Candidate, _ rhs: Candidate) -> Bool {
        if lhs.gap != rhs.gap {
            return lhs.gap < rhs.gap
        }
        if lhs.outgoing.date != rhs.outgoing.date {
            return lhs.outgoing.date > rhs.outgoing.date
        }
        if lhs.outgoing.id != rhs.outgoing.id {
            return lhs.outgoing.id.uuidString < rhs.outgoing.id.uuidString
        }
        return lhs.incoming.id.uuidString < rhs.incoming.id.uuidString
    }
}

//
//  WalletRepository.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// Stores wallets.
public protocol WalletRepository: Sendable {
    func all() async throws -> [Wallet]
    /// The wallet with `id`, or nil when it is not stored.
    func wallet(id: UUID) async throws -> Wallet?
    /// Inserts or updates by `id`.
    func save(_ wallet: Wallet) async throws
    /// Removes the wallet with `id`; does nothing when it is not stored.
    func delete(id: UUID) async throws
}

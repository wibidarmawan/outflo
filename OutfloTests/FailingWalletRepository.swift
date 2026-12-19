//
//  FailingWalletRepository.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import Foundation

/// A wallet store whose every read fails, as when the store can't be opened.
struct FailingWalletRepository: WalletRepository {
    struct ReadFailure: Error {}

    func all() async throws -> [Wallet] {
        throw ReadFailure()
    }

    func wallet(id: UUID) async throws -> Wallet? {
        throw ReadFailure()
    }

    func save(_ wallet: Wallet) async throws {
        throw ReadFailure()
    }

    func delete(id: UUID) async throws {
        throw ReadFailure()
    }
}

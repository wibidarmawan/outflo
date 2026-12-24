//
//  SwiftDataWalletRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Domain
import Foundation
import SwiftData

/// Stores wallets in SwiftData on its own serial model context.
@ModelActor
public actor SwiftDataWalletRepository: WalletRepository {
    public func all() throws -> [Wallet] {
        try modelContext.fetch(FetchDescriptor<WalletModel>()).map(\.entity)
    }

    public func wallet(id: UUID) throws -> Wallet? {
        try model(id: id)?.entity
    }

    public func save(_ wallet: Wallet) throws {
        if let existing = try model(id: wallet.id) {
            existing.update(from: wallet)
        } else {
            modelContext.insert(WalletModel(wallet))
        }
        try modelContext.commit()
    }

    public func delete(id: UUID) throws {
        guard let existing = try model(id: id) else {
            return
        }
        modelContext.delete(existing)
        try modelContext.commit()
    }

    private func model(id: UUID) throws -> WalletModel? {
        var descriptor = FetchDescriptor<WalletModel>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}

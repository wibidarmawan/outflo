//
//  OutfloStore.swift
//  Data
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import SwiftData

/// Opens Outflo's SwiftData store, shared by the app and the App Intent.
public enum OutfloStore {
    /// The store's name; keeps it apart from the spike's default store.
    private static let storeName = "Outflo"

    /// Creates the container holding transactions, categories, category rules, wallets, debts with their payments, money owed and fixed assets.
    /// - Parameter inMemory: true for tests and the fallback when the file store cannot open.
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema([
            TransactionModel.self, CategoryModel.self, CategoryRuleModel.self, WalletModel.self, DebtModel.self,
            DebtPaymentModel.self, MoneyOwedModel.self, FixedAssetModel.self,
        ])
        let configuration = ModelConfiguration(storeName, schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}

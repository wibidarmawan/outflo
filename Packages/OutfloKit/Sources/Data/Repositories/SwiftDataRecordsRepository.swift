//
//  SwiftDataRecordsRepository.swift
//  Data
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import SwiftData

/// Reads and replaces every SwiftData table on its own serial model context.
@ModelActor
public actor SwiftDataRecordsRepository: RecordsRepository {
    public func all() throws -> OutfloRecords {
        try OutfloRecords(
            transactions: modelContext.fetch(FetchDescriptor<TransactionModel>()).map(\.entity),
            categories: modelContext.fetch(FetchDescriptor<CategoryModel>()).map(\.entity),
            categoryRules: modelContext.fetch(FetchDescriptor<CategoryRuleModel>()).map(\.entity),
            wallets: modelContext.fetch(FetchDescriptor<WalletModel>()).map(\.entity),
            debts: modelContext.fetch(FetchDescriptor<DebtModel>()).map(\.entity),
            debtPayments: modelContext.fetch(FetchDescriptor<DebtPaymentModel>()).map(\.entity),
            moneyOwed: modelContext.fetch(FetchDescriptor<MoneyOwedModel>()).map(\.entity),
            fixedAssets: modelContext.fetch(FetchDescriptor<FixedAssetModel>()).map(\.entity)
        )
    }

    public func replaceAll(with records: OutfloRecords) throws {
        // Every read comes before the first change, so a failed one leaves nothing pending in the context.
        let oldModels = try storedModels()
        for model in oldModels {
            modelContext.delete(model)
        }
        for model in Self.models(of: records) {
            modelContext.insert(model)
        }
        try modelContext.commit()
    }

    // MARK: - Helpers

    /// The stored rows of every table.
    private func storedModels() throws -> [any PersistentModel] {
        var models: [any PersistentModel] = []
        models += try modelContext.fetch(FetchDescriptor<TransactionModel>())
        models += try modelContext.fetch(FetchDescriptor<CategoryModel>())
        models += try modelContext.fetch(FetchDescriptor<CategoryRuleModel>())
        models += try modelContext.fetch(FetchDescriptor<WalletModel>())
        models += try modelContext.fetch(FetchDescriptor<DebtModel>())
        models += try modelContext.fetch(FetchDescriptor<DebtPaymentModel>())
        models += try modelContext.fetch(FetchDescriptor<MoneyOwedModel>())
        models += try modelContext.fetch(FetchDescriptor<FixedAssetModel>())
        return models
    }

    /// A new row for each of `records`.
    private static func models(of records: OutfloRecords) -> [any PersistentModel] {
        var models: [any PersistentModel] = []
        models += records.transactions.map(TransactionModel.init)
        models += records.categories.map(CategoryModel.init)
        models += records.categoryRules.map(CategoryRuleModel.init)
        models += records.wallets.map(WalletModel.init)
        models += records.debts.map(DebtModel.init)
        models += records.debtPayments.map(DebtPaymentModel.init)
        models += records.moneyOwed.map(MoneyOwedModel.init)
        models += records.fixedAssets.map(FixedAssetModel.init)
        return models
    }
}
